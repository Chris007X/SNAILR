# Relit ce que la personne écrit dans une étape (US24, étendu le 29 octobre à toute étape) : un appel au LLM par envoi.
# Une réponse aux champs d'une étape « réponse », ou le compte rendu de ce qui a été fait, avec parfois un lien.
# Le LLM n'écrit jamais « faux » ni « refusé » : quand ça ne suffit pas, il pose une question précise.
# Quand ça suffit, il laisse un mot (une phrase qui reprend un détail) et une piste pour la suite, jamais une adresse web.
# Si sa sortie contient un mot interdit, ou si l'appel échoue, un texte neutre prend sa place.
class ReponseHelper
  REGLES = <<~PROMPT
    Quand ça suffit, tu écris aussi un mot : une seule phrase, vingt mots au plus, qui reprend un détail précis de ce que la personne
    a écrit, sans flatterie, sans jugement, sans conseil. Et une piste : une seule phrase pour la suite, une idée, une question à se poser
    ou un petit geste, rien que tu ne saches avec certitude. Jamais d'adresse web, jamais de nom de site ni d'application dans le mot ni dans la piste.
    Tu n'écris jamais les mots « faux », « refusé », « incorrect », « erreur », « mauvais », « raté », ni aucun jugement sur la personne. Aucun point d'exclamation.
    Réponds uniquement en JSON : {"suffisante": true, "mot": "…", "piste": "…"} ou {"suffisante": false, "aide": "…"}. Pas de texte avant ni après.
  PROMPT

  SYSTEM_PROMPT = <<~PROMPT
    Une personne avance vers un objectif personnel, une étape à la fois. Une étape lui demande d'écrire une réponse courte dans un à trois champs.
    Tu lis sa réponse et tu dis si elle suffit pour passer à la suite. Une réponse suffit dès qu'elle répond à la consigne, même brièvement :
    tu n'exiges ni perfection ni longueur.
    Si elle ne suffit pas, tu aides en deux phrases au plus, en vouvoyant : tu reformules la consigne, tu donnes un exemple, ou tu poses une question.
    #{REGLES}
  PROMPT

  # Pour une étape à faire (29 octobre) : la personne raconte ce qu'elle a fait, l'app dit si ça tient.
  # Un détail concret suffit ; des mots sans contenu ne suffisent pas, et l'app demande alors ce détail, une fois.
  COMPTE_RENDU_PROMPT = <<~PROMPT
    Une personne avance vers un objectif personnel, une étape à la fois. Une étape lui demandait de faire quelque chose ;
    elle raconte ce qu'elle a fait, parfois avec un lien dont tu reçois le titre, la description et la durée.
    Tu dis si son compte rendu montre que l'étape a été faite. Il suffit dès qu'il contient au moins un élément concret et propre à cette étape :
    un titre, une idée retenue, un lieu, une durée, un résultat, une difficulté rencontrée, ou un lien dont la page correspond à l'étape.
    Tu n'exiges ni longueur ni perfection, tu fais confiance dès que c'est concret, et tu ne demandes jamais plus d'un détail.
    Des mots sans contenu (« fait », « ok », « j'ai lu », « c'est bon ») ne suffisent pas : tu poses alors une seule question précise
    sur ce qui a été fait, en vouvoyant, en deux phrases au plus.
    #{REGLES}
  PROMPT

  FORBIDDEN = /\b(faux|fausse|refus\w*|incorrect\w*|erreur\w*|mauvais\w*|rat[ée]e?s?|nul\w*)\b/i
  LIEN = %r{https?://|www\.|\.(com|fr|org|net|io)\b}i
  FALLBACK_HELP = "Pouvez-vous préciser chaque réponse en une phrase, avec un exemple concret ?"
  FALLBACK_DETAIL = "Pouvez-vous donner un détail concret : un titre, un lieu, une durée, ce que vous en retenez ?"
  UNAVAILABLE_HELP = "Je n'ai pas pu relire votre compte rendu pour l'instant. Je le garde, et l'étape est faite."
  MOT_MAX = 180
  PISTE_MAX = 220

  Result = Struct.new(:sufficient, :help, :mot, :piste, :raw, :unavailable, keyword_init: true) do
    # Le modèle n'a pas répondu : la personne n'en est pas comptable
    def unavailable? = unavailable == true
  end

  # Rien à relire : des réponses d'un ou deux mots sans contenu, sans lien. Le modèle n'est pas appelé.
  TRIVIAL = /\A(ok|oui|non|fait|faite|c'est fait|c est fait|done|bon|bien|voilà|voila|terminé|termine|fini|rien|\.+|-+)\z/i
  def self.triviale?(contenus, lien: nil)
    return false if lien
    textes = contenus.map { |c| c.to_s.squish }.reject(&:blank?)
    textes.all? { |t| t.match?(TRIVIAL) || t.length < 3 }
  end

  def self.sans_contenu(step)
    Result.new(sufficient: false, help: (step.reponse? ? FALLBACK_HELP : FALLBACK_DETAIL), mot: "", piste: "", raw: "")
  end

  def initialize(step, contenus, lien: nil, chat: ObjectiveSplitter.chat_rapide)
    @step = step
    @contenus = contenus
    @lien = lien
    @chat = chat.with_instructions(step.reponse? ? SYSTEM_PROMPT : COMPTE_RENDU_PROMPT)
  end

  def call
    raw = @chat.ask(request_text).content.to_s
    data = JSON.parse(raw.strip.sub(/\A```(?:json)?\s*/i, "").sub(/\s*```\z/, ""))
    sufficient = data["suffisante"] == true
    Result.new(
      sufficient: sufficient,
      help: sufficient ? "" : clean(data["aide"].to_s),
      mot: sufficient ? phrase(data["mot"], MOT_MAX) : "",
      piste: sufficient ? phrase(data["piste"], PISTE_MAX) : "",
      raw: raw
    )
  rescue StandardError => e
    Rails.logger.error("ReponseHelper étape #{@step.id} : #{e.class} #{e.message}")
    Result.new(sufficient: false, help: UNAVAILABLE_HELP, mot: "", piste: "", raw: nil, unavailable: true)
  end

  private

  def request_text
    labels = @step.champs_list
    answers = labels.each_with_index.map { |label, i| "#{label} : #{@contenus[i].to_s.strip.presence || "(vide)"}" }
    lines = if @step.reponse?
      ["Objectif : #{@step.objective.title}", "Consigne de l'étape : #{@step.title}", "Réponse :", *answers]
    else
      ["Objectif : #{@step.objective.title}", "Étape à faire : #{@step.title}", "Ce que la personne dit avoir fait :", *answers]
    end
    lines << @lien.resume if @lien
    lines.join("\n")
  end

  # Jamais de refus sec : un mot interdit ou un texte vide donnent le texte de repli
  def clean(text)
    cleaned = text.to_s.gsub("!", "").squish
    return (@step.reponse? ? FALLBACK_HELP : FALLBACK_DETAIL) if cleaned.blank? || cleaned.match?(FORBIDDEN)

    cleaned
  end

  # Le mot et la piste : une phrase propre, sans point d'exclamation, sans mot interdit, sans adresse web ; sinon rien
  def phrase(text, max)
    cleaned = text.to_s.gsub("!", "").squish.first(max)
    return "" if cleaned.blank? || cleaned.match?(FORBIDDEN) || cleaned.match?(LIEN)

    cleaned
  end
end
