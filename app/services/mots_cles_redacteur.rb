# Les mots-clés de l'aperçu du parcours (30 octobre) pour les étapes d'un défi déjà découpé : un seul appel pour le défi entier.
# Sert au catalogue, hors ligne ; à l'usage, un défi libre reçoit ses mots-clés avec son découpage.
class MotsClesRedacteur
  SYSTEM_PROMPT = <<~PROMPT
    Un défi personnel est découpé en étapes. Pour chaque étape, écris un mot-clé : deux ou trois mots, 20 caractères au plus,
    qui la résument pour un aperçu du parcours, sous le numéro de l'étape (par exemple « Appli de piano », « 3 raisons »,
    « 20 phrases », « 1 min d'oral », « Quiz des notes »). En français, sans point final, sans point d'exclamation.
    Deux étapes n'ont pas le même mot-clé.
    Réponds uniquement en JSON : {"1":"…","2":"…","3":"…","4":"…","5":"…"}. Pas de texte avant ni après.
  PROMPT

  def initialize(title, etapes, chat: ObjectiveSplitter.chat_rapide)
    @title = title
    @etapes = etapes
    @chat = chat
  end

  # { numero => mot-clé } pour les mots-clés de la bonne longueur, ou nil si le modèle n'a rien donné de lisible
  def call
    lignes = @etapes.map { |e| "#{e["numero"]}. #{e["intitule"]}" }
    raw = @chat.with_instructions(SYSTEM_PROMPT).ask("Défi : #{@title}\nÉtapes :\n#{lignes.join("\n")}").content.to_s
    data = JSON.parse(raw.strip.sub(/\A```(?:json)?\s*/i, "").sub(/\s*```\z/, ""))
    data.each_with_object({}) do |(numero, mot), out|
      mot = mot.to_s.gsub("!", "").squish.sub(/\.\z/, "")
      out[numero.to_i] = mot if Step::MOT_CLE_LONGUEUR.cover?(mot.length)
    end
  rescue StandardError => e
    Rails.logger.error("MotsClesRedacteur « #{@title} » : #{e.class} #{e.message}")
    nil
  end
end
