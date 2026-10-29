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
    unless @step.done || @step.current?
      return render json: { error: "Seule l'étape en cours peut être validée" }, status: :unprocessable_entity
    end

    render json: complete_step(@step)
  end

  # « Envoyer et valider » (US24, étendu le 29 octobre à toute étape) : un appel au LLM par envoi, trois au plus par étape.
  # Une réponse aux champs, ou le compte rendu de ce qui a été fait, avec parfois un lien que l'app lit (titre, description, durée).
  # Suffisant : l'étape est faite, avec un mot et une piste. Sinon une question précise, jamais un refus.
  # Le modèle indisponible n'est jamais compté contre la personne : le compte rendu est gardé, l'étape est faite.
  # Une étape passée sans compte rendu (« Passer à la suite ») peut le recevoir après coup : c'est ce qui la prouve.
  def answer
    apres_coup = @step.done && !@step.prouvee?
    unless @step.current? || apres_coup
      return render json: { error: "Seule l'étape en cours peut recevoir un compte rendu" }, status: :unprocessable_entity
    end

    contenus = Array(params[:contenus]).map { |c| c.to_s.strip.first(Reponse::MAX_LENGTH) }
    if @step.reponses.count >= Reponse::MAX_PER_STEP
      return render json: { error: "Vous pouvez passer à la suite", aides: @step.aides_count, skip: true }, status: :unprocessable_entity
    end

    lien = params[:lien].to_s.strip.presence
    if lien && LienLecteur.normaliser(lien).nil?
      return render json: { error: "Le lien doit commencer par http:// ou https://" }, status: :unprocessable_entity
    end
    if contenus.all?(&:blank?) && lien.nil?
      return render json: { error: "Une réponse, même courte, et je regarde." }, status: :unprocessable_entity
    end
    lecture = lien && LienLecteur.lire(lien)

    Event.track(current_user, "reponse_envoyee", objectif_id: @step.objective_id, numero: @step.position,
                                                   champs: contenus.count(&:present?), lien: lien.present?, apres_coup: apres_coup)
    # Des réponses sans contenu (« ok », « fait ») sont renvoyées sans appel au modèle : la question du détail suffit (29 octobre)
    result = ReponseHelper.triviale?(contenus, lien: lecture) ? ReponseHelper.sans_contenu(@step) : ReponseHelper.new(@step, contenus, lien: lecture).call

    if result.sufficient || result.unavailable?
      reponse = @step.reponses.create!(contenus: contenus, verdict: "acceptee", mot: result.mot, piste: result.piste, relue: !result.unavailable?,
                                        lien: lecture&.url, lien_titre: lecture&.titre, lien_duree: lecture&.duree_s)
      Event.track(current_user, "reponse_acceptee", objectif_id: @step.objective_id, numero: @step.position, essais: @step.reponses.count,
                                                      relue: !result.unavailable?, apres_coup: apres_coup)
      etat = apres_coup ? etat_apres_coup(@step) : complete_step(@step)
      render json: etat.merge(accepted: true, reponse_id: reponse.id, mot: result.mot, piste: result.piste, lien_titre: lecture&.titre,
                              note: (result.help if result.unavailable?), apres_coup: apres_coup)
    else
      @step.reponses.create!(contenus: contenus, verdict: "aidee", aide: result.help, lien: lecture&.url, lien_titre: lecture&.titre, lien_duree: lecture&.duree_s)
      aides = @step.aides_count
      Event.track(current_user, "reponse_aidee", objectif_id: @step.objective_id, numero: @step.position, essais: @step.reponses.count)
      render json: { accepted: false, aide: result.help, aides: aides,
                     skip: !apres_coup && (aides >= 2 || @step.reponses.count >= Reponse::MAX_PER_STEP) }
    end
  rescue ActiveRecord::RecordInvalid => e
    render json: { error: e.record.errors.full_messages.first }, status: :unprocessable_entity
  end

  # La fiche de l'app (29 octobre) : le support de l'étape, écrit une fois et gardé pour tout le monde ; sinon l'app dit qu'elle ne peut pas
  def fiche
    return render json: { error: "Cette étape n'a pas de fiche" }, status: :unprocessable_entity unless @step.fiche_possible?

    texte = FicheRedacteur.pour(@step)
    Event.track(current_user, "fiche_vue", objectif_id: @step.objective_id, numero: @step.position, ecrite: texte.present?)
    if texte
      # Des applications à installer : chaque ligne reçoit un lien de recherche, jamais une adresse écrite par le modèle
      render json: { fiche: texte, recherche: @step.applications? }
    else
      render json: { error: FicheRedacteur::REFUS }, status: :unprocessable_entity
    end
  end

  # Tutos et ressources (29 octobre) : de vrais liens trouvés sur le web pour cette étape, sinon des liens de recherche
  def ressources
    return render json: { error: "Pas de ressources pour cette étape" }, status: :unprocessable_entity unless @step.ressources_possibles?

    ressources = RessourcesWeb.pour(@step)
    Event.track(current_user, "ressources_vues", objectif_id: @step.objective_id, numero: @step.position,
                                                 trouvees: ressources.count { |r| !r.recherche })
    render json: { ressources: ressources.map(&:to_h) }
  end

  private

  # Valide une étape et renvoie l'état pour l'écran : jauge, étape suivante, score en B, parent fait (US04, US11, US16)
  def complete_step(step)
    objective = step.objective
    score = nil
    next_step = nil
    parent_done = false

    unless step.done
      delay = Event.seconds_since_shown(step)
      step.complete!
      Event.track(current_user, "etape_validee", objectif_id: objective.id, numero: step.position, type: step.kind,
                                                 delai_s: delay, sous_etape: step.sub?)
      score = Scoring.award!(current_user, step) if current_user.variant_b?
      next_step = step.siblings.where(done: false).order(:position).first
      Event.track_step_shown(next_step)

      if step.sub? && next_step.nil?
        step.parent.complete!
        Event.track(current_user, "etape_validee", objectif_id: objective.id, numero: step.parent.position,
                                                   type: step.parent.kind, sous_etapes: true)
        Event.track_step_shown(objective.current_step)
        parent_done = true
      end
    end
    objective.refresh_progress!
    # Le défi vient d'être terminé (29 octobre) : son trophée et son parcours, puis le cadeau s'il est prouvé
    if objective.completed?
      objective.terminer!
      marque = debloquer_cadeau!(objective)
      # La dernière étape a rapporté le trophée, et le cadeau s'il vient de tomber (29 octobre)
      if score && !step.sub?
        extra = [{ "type" => "trophee", "nom" => objective.trophee }]
        extra << { "type" => "cadeau", "nom" => marque.nom } if marque
        step.update!(recompenses: step.recompenses + extra)
      end
    end
    next_step ||= step.siblings.where(done: false).order(:position).first

    siblings = step.siblings
    total = siblings.count
    done_count = siblings.done.count
    {
      done_count: done_count,
      total_count: total,
      progress: total.positive? ? (done_count * 100.0 / total).round : 0,
      next_step_id: next_step&.id,
      completed: objective.completed?,
      score: score,
      parent_done: parent_done,
      parent_url: (objective_path(objective) if parent_done),
      trophee: objective.trophee,
      trophee_emoji: objective.trophee_emoji,
      bilan: objective.bilan
    }.merge(cadeau_json(objective))
  end

  # Un compte rendu ajouté après coup : la spirale ne bouge pas, mais le défi peut devenir prouvé et le cadeau se débloquer
  def etat_apres_coup(step)
    objective = step.objective
    debloquer_cadeau!(objective)
    { completed: objective.completed?, prouve: objective.prouve? }.merge(cadeau_json(objective))
  end

  # Le cadeau d'un défi soutenu, pour l'écran : où il en est, jamais pour une personne mineure
  def cadeau_json(objective)
    marque = current_user.mineur? ? nil : MarquePartenaire.pour_defi(objective.title)
    return {} unless marque

    { cadeau: { nom: marque.nom, intitule: marque.intitule, url: partenaire_path(marque),
                debloque: objective.prouve?, a_raconter: objective.etapes_a_raconter.size } }
  end

  # Un défi soutenu terminé avec ses preuves débloque le cadeau de la marque (29 octobre), une fois, jamais pour une personne mineure
  def debloquer_cadeau!(objective)
    return unless objective.prouve? && !current_user.mineur? && (marque = MarquePartenaire.pour_defi(objective.title))
    return if Event.where(user: current_user, name: "cadeau_debloque").where("properties->>'objectif_id' = ?", objective.id.to_s).exists?

    Event.track(current_user, "cadeau_debloque", objectif_id: objective.id, marque: marque.slug)
    marque
  end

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
