# Les trois questions de « C'est fait » pour les étapes d'un défi déjà découpé (29 octobre) : un seul appel pour le défi entier.
# Sert au catalogue, hors ligne ; à l'usage, les questions ne coûtent rien.
class QuestionsRedacteur
  SYSTEM_PROMPT = <<~PROMPT
    Un défi personnel est découpé en étapes. Pour chaque étape donnée, écris trois questions ouvertes, courtes (10 à 90 caractères),
    en vouvoyant, que l'application posera quand la personne dira l'avoir faite, pour qu'elle raconte : ce qu'elle a fait précisément
    (un nom, un titre, un lieu), combien de temps ou combien de fois, et ce qu'elle en pense ou en retient.
    Propres à l'étape, jamais génériques. Aucun point d'exclamation, aucun jugement.
    Réponds uniquement en JSON : {"1":["…","…","…"],"3":["…","…","…"]} avec le numéro de chaque étape demandée. Pas de texte avant ni après.
  PROMPT

  def initialize(title, etapes, chat: ObjectiveSplitter.chat_rapide)
    @title = title
    @etapes = etapes.reject { |e| e["type"] == "reponse" }
    @chat = chat
  end

  # { numero => [q1, q2, q3] } pour les étapes bien formées, ou nil si le modèle n'a rien donné de lisible
  def call
    return {} if @etapes.empty?

    lignes = @etapes.map { |e| "#{e["numero"]}. #{e["intitule"]} (#{e["type"]})" }
    raw = @chat.with_instructions(SYSTEM_PROMPT).ask("Défi : #{@title}\nÉtapes :\n#{lignes.join("\n")}").content.to_s
    data = JSON.parse(raw.strip.sub(/\A```(?:json)?\s*/i, "").sub(/\s*```\z/, ""))
    data.each_with_object({}) do |(numero, questions), out|
      questions = Array(questions).map { |q| q.to_s.gsub("!", "").squish }.reject(&:blank?)
      next unless questions.size == ObjectiveSplitter::QUESTIONS_COUNT && questions.all? { |q| ObjectiveSplitter::QUESTION_LENGTH.cover?(q.length) }

      out[numero.to_i] = questions
    end
  rescue StandardError => e
    Rails.logger.error("QuestionsRedacteur « #{@title} » : #{e.class} #{e.message}")
    nil
  end
end
