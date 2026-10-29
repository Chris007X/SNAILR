# « Trop gros » (US10) : demande à l'IA une étape plus petite, faisable en 15 minutes au plus,
# à placer avant l'étape en cours. Même contrôle de format que le découpage, un second essai au plus.
class StepShrinker
  MAX_MINUTES = 15
  MAX_ATTEMPTS = ObjectiveSplitter::MAX_ATTEMPTS
  KINDS = %w[action quiz].freeze

  SYSTEM_PROMPT = <<~PROMPT
    Une personne trouve une étape de son objectif trop grosse. Tu proposes une seule étape plus petite,
    qui prépare celle-là et peut se faire aujourd'hui, seul, en 15 minutes au plus, avec ce que la personne a chez elle.
    L'étape commence par un verbe à l'infinitif et contient une seule action. Son type est action ou quiz.
    L'intitulé fait entre 8 et 120 caractères. Réponds en français.
    Réponds uniquement en JSON : {"etape":{"type":"action","intitule":"…","duree_min":10}}.
    Pas de texte avant ni après. Ton neutre, aucun jugement, aucun point d'exclamation.
  PROMPT

  Result = Struct.new(:step, :attempts, :raw, :error, keyword_init: true) do
    def success? = error.nil?
  end

  # max_minutes : 15 pour « Trop gros », 5 pour le mode reprise (US19)
  def initialize(step, chat: ObjectiveSplitter.chat_rapide, max_attempts: MAX_ATTEMPTS, max_minutes: MAX_MINUTES)
    @step = step
    @max_minutes = max_minutes
    @chat = chat.with_instructions(SYSTEM_PROMPT.gsub("15 minutes", "#{max_minutes} minutes"))
    @max_attempts = max_attempts
  end

  def call
    prompt = request_text
    attempts = 0
    raw = nil
    error = nil

    while attempts < @max_attempts
      attempts += 1
      raw = @chat.ask(prompt).content.to_s
      step = parse(raw)
      error = validate(step)
      return Result.new(step: step, attempts: attempts, raw: raw) if error.nil?

      Rails.logger.warn("StepShrinker essai #{attempts} refusé : #{error}")
      prompt = ObjectiveSplitter::RETRY_PROMPT
    end

    Result.new(step: nil, attempts: attempts, raw: raw, error: error)
  end

  private

  def request_text
    duration = @step.duration_min ? " (#{@step.duration_min} minutes)" : ""
    "Objectif : #{@step.objective.title}\nÉtape trop grosse : #{@step.title}#{duration}"
  end

  def parse(raw)
    json = raw.strip.sub(/\A```(?:json)?\s*/i, "").sub(/\s*```\z/, "")
    data = JSON.parse(json)
    data = data["etape"] if data.is_a?(Hash) && data.key?("etape")
    return nil unless data.is_a?(Hash)

    {
      title: data["intitule"].to_s.squish,
      duration_min: data["duree_min"],
      kind: data["type"].to_s.strip.downcase
    }
  rescue JSON::ParserError
    nil
  end

  def validate(step)
    return "réponse illisible" if step.nil?
    return "intitulé hors longueur : #{step[:title]}" unless ObjectiveSplitter::TITLE_LENGTH.cover?(step[:title].length)
    return "pas de verbe à l'infinitif : #{step[:title]}" unless step[:title].match?(ObjectiveSplitter::INFINITIVE)
    return "durée invalide : #{step[:duration_min].inspect}" unless step[:duration_min].is_a?(Integer) && step[:duration_min].positive?
    return "étape encore trop longue : #{step[:duration_min]} min" if step[:duration_min] > @max_minutes
    return "type #{step[:kind]}" unless KINDS.include?(step[:kind])

    nil
  end
end
