# Découpe un objectif en tâche de fond (US02) : un seul appel à l'IA par objectif,
# résultat gardé en base, spirale mise à jour en direct par Turbo.
class LlmResponseJob < ApplicationJob
  queue_as :default

  # Remplaçable dans les tests par un faux découpeur.
  class_attribute :splitter_class, default: ObjectiveSplitter

  def perform(objective_id)
    objective = Objective.find(objective_id)
    return if objective.top_steps.exists?

    started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    splitter = splitter_class.new(objective.title)
    # L'étape 1 s'affiche dès qu'elle sort du flux (29 octobre), le reste suit
    splitter.on_first_step = ->(title) { broadcast_first_step(objective, title) } if splitter.respond_to?(:on_first_step=)
    result = splitter.call
    duration_ms = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at) * 1000).round

    objective.assign_attributes(llm_attempts: result.attempts, llm_duration_ms: duration_ms, llm_response: result.raw)
    Event.track(objective.user, "decoupage_recu",
                objectif_id: objective.id, delai_ms: duration_ms, essais: result.attempts,
                succes: result.success?, duree_etape1_min: result.steps&.first&.dig(:duration_min))

    if result.success?
      objective.poser_etapes!(result.steps)
      Event.track_step_shown(objective.current_step)
    else
      Rails.logger.error("Découpage impossible pour l'objectif #{objective.id} : #{result.error}")
      objective.update!(status: :failed)
    end

    broadcast(objective)
  rescue StandardError => e
    Rails.logger.error("LlmResponseJob objectif #{objective_id} : #{e.class} #{e.message}")
    objective&.update(status: :failed)
    broadcast(objective) if objective
    raise
  end

  private

  def broadcast_first_step(objective, title)
    Turbo::StreamsChannel.broadcast_replace_to(
      objective,
      target: "loading-first-step",
      partial: "objectives/loading_first_step",
      locals: { title: title }
    )
  rescue StandardError => e
    Rails.logger.warn("Avant-goût de l'étape 1 non diffusé : #{e.class} #{e.message}")
  end

  def broadcast(objective)
    Turbo::StreamsChannel.broadcast_replace_to(
      objective,
      target: "spiral-section",
      partial: "objectives/spiral",
      locals: { objective: objective, steps: objective.top_steps.sorted }
    )
  end
end
