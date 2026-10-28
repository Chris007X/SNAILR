class LlmResponseJob < ApplicationJob
  queue_as :default

  SYSTEM_PROMPT = <<~PROMPT
    You are an elite Performance Coach. Transform the user's objective into exactly 5 concrete steps.

    Reply with ONLY a valid JSON array — no markdown, no explanation, nothing else.
    Format:
    [
      {
        "position": 1,
        "title": "Short step title",
        "xp_reward": 20,
        "goal": "Clear, measurable definition of success",
        "obstacle": "One potential blocker",
        "quick_fix": "Strategy to overcome the obstacle"
      }
    ]

    Rules:
    - xp_reward across all 5 steps must total exactly 100
    - Each step needs a measurable goal, one obstacle, and a quick_fix
    - Steps must be actionable and time-bound
    - Always answer in French, regardless of the language used by the user
    - Output ONLY the JSON array, no other text
  PROMPT

  # Un seul appel à l'IA par objectif : la phrase saisie sert de titre (Q5).
  def perform(objective_id)
    objective = Objective.find(objective_id)
    return if objective.steps.exists?

    response = RubyLLM.chat.with_instructions(SYSTEM_PROMPT).ask(objective.title)
    steps_json = JSON.parse(response.content.strip)

    steps_json.each do |step_data|
      objective.steps.create!(
        position:  step_data["position"],
        title:     step_data["title"],
        xp_reward: step_data["xp_reward"],
        goal:      step_data["goal"],
        obstacle:  step_data["obstacle"],
        quick_fix: step_data["quick_fix"],
        done:      false
      )
    end

    objective.update!(status: :in_progress) if objective.in_creation?

    Turbo::StreamsChannel.broadcast_replace_to(
      objective,
      target: "spiral-section",
      partial: "objectives/spiral",
      locals: { objective: objective, steps: objective.steps.sorted }
    )
  end
end
