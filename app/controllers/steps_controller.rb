class StepsController < ApplicationController
  # Remplaçable dans les tests par un faux service.
  class_attribute :shrinker_class, default: StepShrinker

  before_action :set_step, except: []

  # Sous-spirale d'une étape redécoupée (US11)
  def show
    @steps = @step.substeps.sorted
  end

  # « Redécouper » (US11) : cinq sous-étapes, profondeur 2 au plus
  def split
    unless @step.splittable?
      return redirect_to objective_path(@step.objective), alert: "Cette étape ne peut pas être redécoupée"
    end

    @step.update!(substeps_status: "pending")
    Event.track(current_user, "trop_gros", objectif_id: @step.objective_id, numero: @step.position, sous_etapes: true)
    SubstepsJob.perform_later(@step.id)
    redirect_to step_path(@step)
  end

  # « Trop gros » (US10) : une étape de 15 minutes au plus s'insère avant l'étape en cours.
  def shrink
    objective = @step.objective
    return shrink_error("Seule l'étape en cours peut être redécoupée") unless @step.current?
    return shrink_error("Ce chemin a déjà #{Objective::MAX_STEPS} étapes") if @step.siblings.count >= Objective::MAX_STEPS

    Event.track(current_user, "trop_gros", objectif_id: objective.id, numero: @step.position)
    result = shrinker_class.new(@step).call

    unless result.success?
      Rails.logger.error("Trop gros impossible pour l'étape #{@step.id} : #{result.error}")
      return shrink_error("Je n'ai pas trouvé plus petit. Essayez cette étape telle quelle.")
    end

    new_step = objective.insert_step_before!(@step, result.step)
    Event.track_step_shown(new_step)
    respond_to do |format|
      format.json { render json: { new_step_id: new_step.id, title: new_step.title, duration_min: new_step.duration_min } }
      # Depuis l'écran Ordre des étapes (US23)
      format.html { redirect_to ordre_objective_path(objective), notice: "Étape coupée : « #{new_step.title} », #{new_step.duration_min} min" }
    end
  end

  # « Pas aujourd'hui » (US18) : repousse l'étape en cours au créneau choisi, sans pénalité.
  def postpone
    return render json: { error: "Seule l'étape en cours peut être repoussée" }, status: :unprocessable_entity unless @step.current?

    at = @step.postpone!(params[:slot].to_s, params[:at])
    Event.track(current_user, "pas_aujourdhui", objectif_id: @step.objective_id, numero: @step.position, creneau: params[:slot].to_s, date: at.iso8601)

    render json: { postponed_until: at.iso8601, label: helpers.slot_label(at) }
  rescue ArgumentError
    render json: { error: "Choisissez un moment à venir" }, status: :unprocessable_entity
  end

  # Intention d'implémentation (US21) : où et quand la personne fera cette étape.
  def intention
    return render json: { error: "Cette étape est déjà faite" }, status: :unprocessable_entity if @step.done

    intention = @step.record_intention!(place: params[:place], at: params[:at])
    Event.track(current_user, "intention_saisie",
                objectif_id: @step.objective_id, numero: @step.position,
                lieu_rempli: intention.place.present?, moment_rempli: intention.at.present?)

    render json: { place: intention.place, label: intention.at && helpers.slot_label(intention.at) }
  rescue ArgumentError
    render json: { error: "Choisissez un moment à venir" }, status: :unprocessable_entity
  rescue ActiveRecord::RecordInvalid => e
    render json: { error: e.record.errors.full_messages.first }, status: :unprocessable_entity
  end

  # « C'est fait » (US04) : seule l'étape en cours se valide, et jamais dans l'autre sens.
  # En version B, l'étape validée rapporte des points (US16).
  # La dernière sous-étape faite valide aussi l'étape parente (US11).
  def mark_step_as_done
    objective = @step.objective

    unless @step.done || @step.current?
      return render json: { error: "Seule l'étape en cours peut être validée" }, status: :unprocessable_entity
    end

    score = nil
    next_step = nil
    parent_done = false
    unless @step.done
      delay = Event.seconds_since_shown(@step)
      @step.complete!
      Event.track(current_user, "etape_validee", objectif_id: objective.id, numero: @step.position, type: @step.kind,
                                                 delai_s: delay, sous_etape: @step.sub?)
      score = Scoring.award!(current_user, @step) if current_user.variant_b?
      next_step = @step.siblings.where(done: false).order(:position).first
      Event.track_step_shown(next_step)

      if @step.sub? && next_step.nil?
        @step.parent.complete!
        Event.track(current_user, "etape_validee", objectif_id: objective.id, numero: @step.parent.position,
                                                   type: @step.parent.kind, sous_etapes: true)
        Event.track_step_shown(objective.current_step)
        parent_done = true
      end
    end
    objective.refresh_progress!
    next_step ||= @step.siblings.where(done: false).order(:position).first

    siblings = @step.siblings
    total = siblings.count
    done_count = siblings.done.count
    render json: {
      done_count: done_count,
      total_count: total,
      progress: total.positive? ? (done_count * 100.0 / total).round : 0,
      next_step_id: next_step&.id,
      completed: objective.completed?,
      score: score,
      parent_done: parent_done,
      parent_url: (objective_path(objective) if parent_done)
    }
  end

  private

  def shrink_error(message)
    respond_to do |format|
      format.json { render json: { error: message }, status: :unprocessable_entity }
      format.html { redirect_to ordre_objective_path(@step.objective), alert: message }
    end
  end

  def set_step
    @step = Step.find(params[:id])
    head :forbidden unless @step.objective.user == current_user
  end
end
