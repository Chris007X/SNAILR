# Redécoupe une étape en cinq sous-étapes (US11), avec le même découpeur que l'objectif.
# La sous-spirale est mise à jour en direct par Turbo sur la page de l'étape.
class SubstepsJob < ApplicationJob
  queue_as :default

  class_attribute :splitter_class, default: ObjectiveSplitter

  # Même format que le découpage d'un objectif, mais pour une seule étape.
  SYSTEM_PROMPT = <<~PROMPT
    Tu découpes une étape d'un objectif personnel en exactement 5 sous-étapes plus petites qui, mises bout à bout, accomplissent cette étape et rien d'autre.
    La sous-étape 1 doit pouvoir se faire aujourd'hui, seul, en 30 minutes au plus, avec ce que la personne a chez elle.
    Chaque sous-étape commence par un verbe à l'infinitif et contient une seule action.
    Chaque sous-étape a un type parmi : action, defi, lecture, quiz, preuve, pause.
    Deux sous-étapes consécutives n'ont jamais le même type. La sous-étape 1 est de type action ou quiz.
    Chaque intitulé fait entre 8 et 120 caractères. Réponds en français, quelle que soit la langue.
    Réponds uniquement en JSON : {"etapes":[{"numero":1,"type":"action","intitule":"…","duree_min":10}, …]}.
    Pas de texte avant ni après. Ton neutre, aucun jugement, aucun point d'exclamation.
  PROMPT

  def perform(step_id)
    step = Step.find(step_id)
    return if step.sub? || step.substeps.exists?

    request = "Objectif : #{step.objective.title}\nÉtape à découper : #{step.title}#{" (#{step.duration_min} minutes)" if step.duration_min}"
    result = splitter_class.new(request, instructions: SYSTEM_PROMPT).call

    if result.success?
      Step.transaction do
        result.steps.each { |attrs| step.substeps.create!(attrs.merge(objective: step.objective, done: false)) }
        step.update!(substeps_status: "ready")
      end
      Event.track_step_shown(step.substeps.sorted.first)
    else
      Rails.logger.error("Redécoupage impossible pour l'étape #{step.id} : #{result.error}")
      step.update!(substeps_status: "failed")
    end

    broadcast(step)
  rescue StandardError => e
    Rails.logger.error("SubstepsJob étape #{step_id} : #{e.class} #{e.message}")
    step&.update(substeps_status: "failed")
    broadcast(step) if step
    raise
  end

  private

  def broadcast(step)
    Turbo::StreamsChannel.broadcast_replace_to(
      step,
      target: "spiral-section",
      partial: "objectives/spiral",
      locals: { objective: step.objective, steps: step.substeps.sorted, parent: step }
    )
  end
end
