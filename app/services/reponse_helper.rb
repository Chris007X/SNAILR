# Aide à formuler une réponse (US24) : un appel au LLM par envoi.
# Le LLM n'écrit jamais « faux » ni « refusé » : il reformule la consigne, donne un exemple ou pose une question.
# Si sa sortie contient un mot interdit, ou si l'appel échoue, un texte neutre prend sa place.
class ReponseHelper
  SYSTEM_PROMPT = <<~PROMPT
    Une personne avance vers un objectif personnel, une étape à la fois. Une étape lui demande d'écrire une réponse courte dans un à trois champs.
    Tu lis sa réponse et tu dis si elle suffit pour passer à la suite. Une réponse suffit dès qu'elle répond à la consigne, même brièvement :
    tu n'exiges ni perfection ni longueur.
    Si elle ne suffit pas, tu aides en deux phrases au plus, en vouvoyant : tu reformules la consigne, tu donnes un exemple, ou tu poses une question.
    Tu n'écris jamais les mots « faux », « refusé », « incorrect », « erreur », « mauvais », « raté », ni aucun jugement sur la personne. Aucun point d'exclamation.
    Réponds uniquement en JSON : {"suffisante": true, "aide": ""} ou {"suffisante": false, "aide": "…"}. Pas de texte avant ni après.
  PROMPT

  FORBIDDEN = /\b(faux|fausse|refus\w*|incorrect\w*|erreur\w*|mauvais\w*|rat[ée]e?s?|nul\w*)\b/i
  FALLBACK_HELP = "Pouvez-vous préciser chaque réponse en une phrase, avec un exemple concret ?"
  UNAVAILABLE_HELP = "Je n'ai pas pu lire votre réponse pour l'instant. Vous pouvez la garder et passer à la suite."

  Result = Struct.new(:sufficient, :help, :raw, keyword_init: true)

  def initialize(step, contenus, chat: ObjectiveSplitter.chat_rapide)
    @step = step
    @contenus = contenus
    @chat = chat.with_instructions(SYSTEM_PROMPT)
  end

  def call
    raw = @chat.ask(request_text).content.to_s
    data = JSON.parse(raw.strip.sub(/\A```(?:json)?\s*/i, "").sub(/\s*```\z/, ""))
    sufficient = data["suffisante"] == true
    help = sufficient ? "" : clean(data["aide"].to_s)
    Result.new(sufficient: sufficient, help: help, raw: raw)
  rescue StandardError => e
    Rails.logger.error("ReponseHelper étape #{@step.id} : #{e.class} #{e.message}")
    Result.new(sufficient: false, help: UNAVAILABLE_HELP, raw: nil)
  end

  private

  def request_text
    labels = @step.champs_list
    answers = labels.each_with_index.map { |label, i| "#{label} : #{@contenus[i].to_s.strip.presence || "(vide)"}" }
    "Objectif : #{@step.objective.title}\nConsigne de l'étape : #{@step.title}\nRéponse :\n#{answers.join("\n")}"
  end

  # Jamais de refus sec : un mot interdit ou un texte vide donnent le texte de repli
  def clean(text)
    text = text.delete("!").squish
    return FALLBACK_HELP if text.blank? || text.match?(FORBIDDEN)

    text
  end
end
