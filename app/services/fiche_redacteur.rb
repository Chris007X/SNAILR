# La fiche de l'app (29 octobre) : quand une étape demande un support court (une fiche, une liste, des phrases, une checklist),
# l'app l'écrit elle-même, une fois, et le garde en cache pour tout le monde. Rien d'inventé : le modèle répond NON quand
# le support ne peut pas s'écrire de mémoire sans risque (un texte précis, une loi, un chiffre officiel), et l'app le dit.
class FicheRedacteur
  SYSTEM_PROMPT = <<~PROMPT
    Une personne avance vers un objectif personnel, une étape à la fois. Une étape lui demande de lire ou d'utiliser un support court :
    une fiche, une liste, des phrases, des règles, une checklist. Tu écris ce support, prêt à l'emploi, d'après l'intitulé de l'étape.
    En français, sauf quand l'étape porte sur une langue étrangère : alors chaque ligne donne la phrase dans cette langue puis sa traduction.
    Entre 8 et 25 lignes, une par élément, courtes, sans titre, sans numérotation, sans adresse web, sans point d'exclamation, sans conseil.
    Quand l'étape demande de télécharger ou d'installer une application : trois à cinq applications réelles et connues, une par ligne,
    « Nom — ce qu'elle apporte, gratuite ou avec un abonnement », rien d'autre.
    Seulement ce que tu sais avec certitude. Si le support demandé ne peut pas s'écrire de mémoire sans risque d'erreur
    (un texte précis, un article, une loi, une actualité, un chiffre officiel, un contenu propre à une marque ou à un lieu), réponds exactement : NON.
    Réponds par le texte seul, sans rien avant ni après.
  PROMPT
  MAX_LINES = 25
  MAX_LENGTH = 2000
  REFUS = "Je ne peux pas écrire ce support sans risque de me tromper. Cherchez-le avec les mots de l'étape, et collez le lien quand c'est fait."

  class << self
    # Dans les tests : un faux chat, ou rien du tout (l'app répond qu'elle ne peut pas)
    def avec(chat)
      previous = @chat
      @chat = chat
      yield
    ensure
      @chat = previous
    end

    def desactiver!
      @chat = :aucun
    end

    def chat
      @chat.nil? ? ObjectiveSplitter.chat_rapide : @chat
    end

    # La fiche d'une étape, écrite une fois par intitulé (défi + étape) et gardée pour tout le monde
    def pour(step)
      key = "fiche/v1/#{Digest::SHA1.hexdigest("#{ObjectifRecommande.normalize(step.objective.title)}|#{ObjectifRecommande.normalize(step.title)}")}"
      Rails.cache.fetch(key, expires_in: 90.days) { new(step).call }
    end
  end

  def initialize(step, chat: self.class.chat)
    @step = step
    @chat = chat
  end

  # Le texte de la fiche, ou nil quand l'app ne peut pas l'écrire
  def call
    return nil if @chat == :aucun

    raw = @chat.with_instructions(SYSTEM_PROMPT).ask("Défi : #{@step.objective.title}\nÉtape : #{@step.title}").content.to_s
    texte = raw.gsub("!", "").strip.sub(/\A```\w*\s*/, "").sub(/\s*```\z/, "")
    return nil if texte.blank? || texte.match?(/\ANON\b/i) || texte.match?(ReponseHelper::LIEN)

    lignes = texte.lines.map { |l| l.strip.sub(/\A(?:[-*•]|\d+[.)])\s*/, "") }.reject(&:blank?).first(MAX_LINES)
    lignes.join("\n").first(MAX_LENGTH).presence
  rescue StandardError => e
    Rails.logger.error("FicheRedacteur étape #{@step.id} : #{e.class} #{e.message}")
    nil
  end
end
