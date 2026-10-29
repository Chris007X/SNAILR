# « Votre parcours » (29 octobre) : à la fin d'un défi, trois phrases qui racontent ce que la personne a fait,
# écrites à partir de ses propres comptes rendus, jamais à partir d'autre chose. Sans le modèle : les dates suffisent.
class BilanRedacteur
  SYSTEM_PROMPT = <<~PROMPT
    Une personne vient de terminer un défi personnel en cinq étapes. Tu reçois le défi, ses étapes et, pour chacune,
    ce qu'elle a écrit après l'avoir faite. Tu écris « son parcours » : deux ou trois phrases, soixante mots au plus, en vouvoyant,
    qui racontent ce qu'elle a fait, dans l'ordre, en reprenant ses propres mots et détails. Tu n'ajoutes rien qu'elle n'ait écrit,
    tu ne juges pas, tu ne félicites pas, tu ne conseilles pas. Aucun point d'exclamation, aucune adresse web.
    Réponds par le texte seul, sans titre ni guillemets.
  PROMPT
  MAX = 700

  class << self
    # Dans les tests : un faux chat, ou rien du tout (le texte de repli)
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
  end

  def initialize(objective, chat: self.class.chat)
    @objective = objective
    @chat = chat
  end

  def call
    return repli if @chat == :aucun || comptes_rendus.empty?

    texte = @chat.with_instructions(SYSTEM_PROMPT).ask(request_text).content.to_s.gsub("!", "").squish
    texte = couper(texte)
    texte.blank? || texte.match?(ReponseHelper::FORBIDDEN) || texte.match?(ReponseHelper::LIEN) ? repli : texte
  rescue StandardError => e
    Rails.logger.error("BilanRedacteur défi #{@objective.id} : #{e.class} #{e.message}")
    repli
  end

  private

  # Trop long : on garde les phrases entières qui tiennent, jamais une phrase coupée
  def couper(texte)
    return texte if texte.length <= MAX

    fin = texte[0, MAX].rindex(/[.?…]/)
    fin ? texte[0..fin] : texte[0, MAX]
  end

  def steps
    @steps ||= @objective.top_steps.sorted.to_a
  end

  def comptes_rendus
    @comptes_rendus ||= steps.filter_map do |step|
      reponse = step.reponse_acceptee
      next unless reponse

      texte = reponse.contenus.map(&:to_s).reject(&:blank?).join(" ")
      texte = "#{texte} (lien : « #{reponse.lien_titre} »)" if reponse.lien_titre.present?
      "Étape #{step.position} « #{step.title} » : #{texte}"
    end
  end

  def request_text
    ["Défi : #{@objective.title}", *comptes_rendus].join("\n")
  end

  # Sans modèle ni compte rendu : ce que les dates disent, et rien d'autre
  def repli
    dates = steps.filter_map(&:done_at).sort
    return "#{steps.size} étape#{"s" if steps.size > 1} faite#{"s" if steps.size > 1}." if dates.empty?

    debut = ApplicationController.helpers.day_label(dates.first)
    fin = ApplicationController.helpers.day_label(dates.last)
    debut == fin ? "#{steps.size} étapes faites le #{fin}." : "#{steps.size} étapes faites, du #{debut} au #{fin}."
  end
end
