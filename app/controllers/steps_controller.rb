class StepsController < ApplicationController
  # Remplaçable dans les tests par un faux service.
  class_attribute :shrinker_class, default: StepShrinker

  # « Trop gros » (US10) : une étape de 15 minutes au plus s'insère avant l'étape en cours.
  def shrink
    step = Step.find(params[:id])
    objective = step.objective
    return head :forbidden unless objective.user == current_user
    return render json: { error: "Seule l'étape en cours peut être redécoupée" }, status: :unprocessable_entity unless step.current?
    return render json: { error: "Ce chemin a déjà #{Objective::MAX_STEPS} étapes" }, status: :unprocessable_entity if objective.steps.count >= Objective::MAX_STEPS

    Event.track(current_user, "trop_gros", objectif_id: objective.id, numero: step.position)
    result = shrinker_class.new(step).call

    unless result.success?
      Rails.logger.error("Trop gros impossible pour l'étape #{step.id} : #{result.error}")
      return render json: { error: "Je n'ai pas trouvé plus petit. Essayez cette étape telle quelle." }, status: :unprocessable_entity
    end

    new_step = objective.insert_step_before!(step, result.step)
    Event.track_step_shown(new_step)
    render json: { new_step_id: new_step.id, title: new_step.title, duration_min: new_step.duration_min }
  end

  # « Pas aujourd'hui » (US18) : repousse l'étape en cours au créneau choisi, sans pénalité.
  def postpone
    step = Step.find(params[:id])
    return head :forbidden unless step.objective.user == current_user
    return render json: { error: "Seule l'étape en cours peut être repoussée" }, status: :unprocessable_entity unless step.current?

    at = step.postpone!(params[:slot].to_s, params[:at])
    Event.track(current_user, "pas_aujourdhui", objectif_id: step.objective_id, numero: step.position, creneau: params[:slot].to_s, date: at.iso8601)

    render json: { postponed_until: at.iso8601, label: helpers.slot_label(at) }
  rescue ArgumentError
    render json: { error: "Choisissez un moment à venir" }, status: :unprocessable_entity
  end

  # Intention d'implémentation (US21) : où et quand la personne fera cette étape.
  def intention
    step = Step.find(params[:id])
    return head :forbidden unless step.objective.user == current_user
    return render json: { error: "Cette étape est déjà faite" }, status: :unprocessable_entity if step.done

    intention = step.record_intention!(place: params[:place], at: params[:at])
    Event.track(current_user, "intention_saisie",
                objectif_id: step.objective_id, numero: step.position,
                lieu_rempli: intention.place.present?, moment_rempli: intention.at.present?)

    render json: { place: intention.place, label: intention.at && helpers.slot_label(intention.at) }
  rescue ArgumentError
    render json: { error: "Choisissez un moment à venir" }, status: :unprocessable_entity
  rescue ActiveRecord::RecordInvalid => e
    render json: { error: e.record.errors.full_messages.first }, status: :unprocessable_entity
  end

  # « C'est fait » (US04) : seule l'étape en cours se valide, et jamais dans l'autre sens.
  # En version B, l'étape validée rapporte des points (US16).
  def mark_step_as_done
    step = Step.find(params[:id])
    objective = step.objective
    return head :forbidden unless objective.user == current_user

    unless step.done || step.current?
      return render json: { error: "Seule l'étape en cours peut être validée" }, status: :unprocessable_entity
    end

    score = nil
    next_step = nil
    unless step.done
      delay = Event.seconds_since_shown(step)
      step.complete!
      Event.track(current_user, "etape_validee", objectif_id: objective.id, numero: step.position, type: step.kind, delai_s: delay)
      score = Scoring.award!(current_user, step) if current_user.variant_b?
      next_step = objective.current_step
      Event.track_step_shown(next_step)
    end
    objective.refresh_progress!
    next_step ||= objective.current_step

    render json: {
      done_count: objective.steps.done.count,
      total_count: objective.steps.count,
      progress: objective.progress,
      next_step_id: next_step&.id,
      completed: objective.completed?,
      score: score
    }
  end
end
