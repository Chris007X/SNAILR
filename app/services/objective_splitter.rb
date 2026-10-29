# Découpe un objectif en 5 étapes avec l'IA (US02, prompt de la partie 15.4 du dossier).
# Contrôle le format côté serveur et refait un essai au plus si la réponse est mauvaise.
class ObjectiveSplitter
  STEP_COUNT = 5
  MAX_ATTEMPTS = 2
  FIRST_STEP_MAX_MINUTES = 30
  TITLE_LENGTH = 8..120
  KINDS = %w[action defi lecture quiz preuve pause reponse].freeze
  FIRST_STEP_KINDS = %w[action quiz].freeze
  CHAMPS_COUNT = 1..3
  CHAMP_LENGTH = 2..60
  QUESTIONS_COUNT = 3
  QUESTION_LENGTH = 10..90
  INFINITIVE = /\A(?:s'|se |s’)?\p{L}+(?:er|ir|re|oir)\b/i

  SYSTEM_PROMPT = <<~PROMPT
    Tu découpes un objectif personnel en exactement 5 étapes.
    L'étape 1 doit pouvoir se faire aujourd'hui, seul, en 30 minutes au plus, avec ce que la personne a chez elle.
    Chaque étape commence par un verbe à l'infinitif et contient une seule action.
    Chaque étape a un type parmi : action, defi, lecture, quiz, preuve, pause, reponse.
    Une étape de type reponse se fait dans l'application : la personne écrit sa réponse dans un à trois champs, jamais sur papier ;
    son intitulé est une consigne (par exemple « Lister trois compétences que vous aimez utiliser ») et elle porte "champs",
    la liste des libellés des champs attendus (par exemple ["Compétence 1","Compétence 2","Compétence 3"]), un à trois libellés de 2 à 60 caractères.
    Deux étapes consécutives n'ont jamais le même type. L'étape 1 est de type action ou quiz.
    Les étapes 2 à 5 peuvent être plus larges, mais restent concrètes.
    Chaque étape qui n'est pas de type reponse porte "questions" : trois questions ouvertes, courtes (10 à 90 caractères), en vouvoyant,
    que l'application posera quand la personne dira l'avoir faite, pour qu'elle raconte : ce qu'elle a fait précisément (un nom, un titre,
    un lieu), combien de temps ou combien de fois, et ce qu'elle en pense ou en retient. Propres à l'étape, jamais génériques.
    Chaque intitulé fait entre 8 et 120 caractères. Réponds en français, quelle que soit la langue de l'objectif.
    Réponds uniquement en JSON : {"etapes":[{"numero":1,"type":"action","intitule":"…","duree_min":15,"questions":["…","…","…"]}, {"numero":2,"type":"reponse","intitule":"…","duree_min":10,"champs":["…","…"]}, …]}.
    Pas de texte avant ni après. Ton neutre, aucun jugement, aucun point d'exclamation.
  PROMPT

  RETRY_PROMPT = "Ta réponse ne respectait pas le format. Recommence."

  Result = Struct.new(:steps, :attempts, :raw, :error, keyword_init: true) do
    def success? = error.nil?
  end

  # L'intitulé de la première étape, tel qu'il apparaît dans le JSON en cours de réception
  FIRST_TITLE = /"intitule"\s*:\s*"((?:[^"\\]|\\.)*)"/

  # Appelé avec l'intitulé de l'étape 1 dès qu'il est lisible dans le flux (29 octobre), avant la fin de la réponse
  attr_accessor :on_first_step

  # Les règles de forme, aussi pour vérifier un découpage venu d'ailleurs (catalogue)
  def self.valider(steps)
    allocate.send(:validate, steps)
  end

  # Le chat de l'app (29 octobre) : sans phase de réflexion du modèle. Mesuré sur un défi libre : 1,9 s au lieu de 14 s,
  # réponse toujours valide. Partagé par le découpeur, les sous-étapes, « + simple » et l'aide aux réponses.
  def self.chat_rapide
    RubyLLM.chat.with_thinking(budget: 0)
  end

  # instructions : le prompt système, remplacé par SubstepsJob pour découper une étape (US11)
  def initialize(title, chat: self.class.chat_rapide, max_attempts: MAX_ATTEMPTS, instructions: SYSTEM_PROMPT)
    @title = title
    @chat = chat.with_instructions(instructions)
    @max_attempts = max_attempts
  end

  def call
    prompt = @title
    attempts = 0
    raw = nil
    error = nil

    while attempts < @max_attempts
      attempts += 1
      raw = ask(prompt)
      steps = parse(raw)
      error = validate(steps)
      return Result.new(steps: steps, attempts: attempts, raw: raw) if error.nil?

      Rails.logger.warn("ObjectiveSplitter essai #{attempts} refusé : #{error}")
      prompt = RETRY_PROMPT
    end

    Result.new(steps: nil, attempts: attempts, raw: raw, error: error)
  end

  private

  # Sans écouteur, un appel simple. Avec, la réponse est lue en flux et l'étape 1 annoncée dès que son intitulé est complet.
  def ask(prompt)
    return @chat.ask(prompt).content.to_s unless @on_first_step

    buffer = +""
    announced = false
    message = @chat.ask(prompt) do |chunk|
      next if announced

      buffer << chunk.content.to_s
      if (m = buffer.match(FIRST_TITLE))
        announced = true
        title = begin
          JSON.parse(%("#{m[1]}"))
        rescue JSON::ParserError
          m[1]
        end
        @on_first_step.call(title.to_s.squish)
      end
    end
    message.content.to_s
  end

  def parse(raw)
    json = raw.strip.sub(/\A```(?:json)?\s*/i, "").sub(/\s*```\z/, "")
    data = JSON.parse(json)
    data = data["etapes"] if data.is_a?(Hash)
    return nil unless data.is_a?(Array)

    data.map do |step|
      next unless step.is_a?(Hash)

      kind = step["type"].to_s.strip.downcase
      # Les champs d'une étape réponse, ou les trois questions de « C'est fait » (29 octobre) : les deux vivent dans champs
      champs = kind == "reponse" ? Array(step["champs"]) : Array(step["questions"])
      champs = champs.map { |c| c.to_s.squish }.reject(&:blank?)
      {
        position: step["numero"],
        title: step["intitule"].to_s.squish,
        duration_min: step["duree_min"],
        kind: kind,
        champs: (champs.any? ? champs : nil)
      }
    end
  rescue JSON::ParserError
    nil
  end

  def validate(steps)
    return "réponse illisible" if steps.nil? || steps.any?(&:nil?)
    return "#{steps.size} étapes au lieu de #{STEP_COUNT}" unless steps.size == STEP_COUNT
    return "numéros non consécutifs" unless steps.map { |s| s[:position] } == (1..STEP_COUNT).to_a

    steps.each do |step|
      return "intitulé hors longueur : #{step[:title]}" unless TITLE_LENGTH.cover?(step[:title].length)
      return "pas de verbe à l'infinitif : #{step[:title]}" unless step[:title].match?(INFINITIVE)
      return "durée invalide : #{step[:duration_min].inspect}" unless step[:duration_min].is_a?(Integer) && step[:duration_min] >= 0
      return "type inconnu : #{step[:kind]}" unless KINDS.include?(step[:kind])

      if step[:kind] == "reponse"
        champs = step[:champs] || []
        return "champs manquants : #{step[:title]}" unless CHAMPS_COUNT.cover?(champs.size)
        return "libellé de champ hors longueur : #{champs.inspect}" unless champs.all? { |c| CHAMP_LENGTH.cover?(c.length) }
        return "consigne sur papier : #{step[:title]}" if step[:title].match?(/papier|feuille|carnet|cahier/i)
      elsif step[:champs]
        # Les questions sont les bienvenues, jamais exigées : mal formées, l'étape garde celles de son type
        questions = step[:champs]
        step[:champs] = nil unless questions.size == QUESTIONS_COUNT && questions.all? { |q| QUESTION_LENGTH.cover?(q.length) }
      end
    end

    first = steps.first
    return "étape 1 trop longue : #{first[:duration_min]} min" if first[:duration_min] > FIRST_STEP_MAX_MINUTES
    return "étape 1 sans durée" if first[:duration_min].zero?
    return "étape 1 de type #{first[:kind]}" unless FIRST_STEP_KINDS.include?(first[:kind])

    steps.each_cons(2) do |a, b|
      return "deux types identiques de suite : #{a[:kind]}" if a[:kind] == b[:kind]
    end

    nil
  end
end
