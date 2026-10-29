# Des ressources réelles trouvées sur le web pour une étape (29 octobre) : un tuto, une vidéo, un article.
# Gemini cherche avec Google Search ; l'app ne garde que les adresses rendues par la recherche, jamais une adresse écrite
# par le modèle, les suit jusqu'à la page réelle et en lit le titre (et la durée d'une vidéo). Gardées en cache pour tout
# le monde, par défi et par étape.
# Toujours trois, et toujours différentes (30 octobre) : pas deux fois la même page, la même chaîne ou le même sujet,
# d'autres sites d'abord ; s'il en manque, des recherches de trois sortes (vidéos, articles, images) complètent.
class RessourcesWeb
  Ressource = Struct.new(:titre, :url, :site, :duree, :auteur, :recherche, keyword_init: true)

  NOMBRE = 3
  # Des mots trop courants pour dire que deux titres parlent de la même chose
  MOTS_VIDES = %w[les des une pour sur avec dans comment faire votre vos son ses aux par est qui que the and how to tuto tutoriel
                  video guide facile debutant debutants cours lecon partie].to_set.freeze
  REDIRECTION = "vertexaisearch.cloud.google.com"
  PROMPT = <<~PROMPT
    Trouve sur le web cinq ressources en français pour aider une personne à réaliser cette étape de son défi.
    Elles doivent être variées : au moins une vidéo courte de tutoriel et au moins un article ou un guide écrit,
    venant de sites ou de chaînes différents, et qui n'expliquent pas toutes la même chose de la même façon.
    Une ligne par ressource : son titre et son site.
  PROMPT

  class << self
    # Dans les tests : une fabrique de faux chats, ou aucun modèle (les liens de recherche seulement)
    def avec(factory)
      previous = @factory
      @factory = factory
      yield
    ensure
      @factory = previous
    end

    def desactiver!
      @factory = :aucun
    end

    def factory
      @factory.nil? ? -> { ObjectiveSplitter.chat_rapide } : @factory
    end

    # Les ressources d'une étape : trouvées, gardées 30 jours ; les liens de recherche seuls, gardés une heure
    def pour(step)
      key = "ressources/v2/#{Digest::SHA1.hexdigest("#{ObjectifRecommande.normalize(step.objective.title)}|#{ObjectifRecommande.normalize(step.title)}")}"
      cached = Rails.cache.read(key)
      return cached if cached

      ressources = new(step).call
      Rails.cache.write(key, ressources, expires_in: ressources.any? { |r| !r.recherche } ? 30.days : 1.hour)
      ressources
    end
  end

  def initialize(step, factory: self.class.factory)
    @step = step
    @factory = factory
  end

  # Toujours trois : les trouvées les plus variées d'abord, puis des recherches pour compléter
  def call
    trouvees = @factory == :aucun ? [] : choisir(chercher)
    trouvees + recherches.first(NOMBRE - trouvees.size)
  end

  private

  # Une recherche Google par Gemini ; seules comptent les sources qu'elle rend, suivies jusqu'à leur page
  def chercher
    chat = @factory.call.with_params(tools: [{ google_search: {} }])
    message = chat.ask("#{PROMPT}\nDéfi : #{@step.objective.title}\nÉtape : #{@step.title}")
    body = message.raw.respond_to?(:body) ? message.raw.body : message.raw
    chunks = body.is_a?(Hash) ? Array(body.dig("candidates", 0, "groundingMetadata", "groundingChunks")) : []
    uris = chunks.filter_map { |c| c.dig("web", "uri") }.uniq.first(8)
    urls = uris.map { |uri| Thread.new { suivre(uri) } }.map(&:value).compact.uniq { |u| u.sub(%r{/\z}, "") }
    urls.map { |url| Thread.new { decrire(url) } }.map(&:value)
  rescue StandardError => e
    Rails.logger.error("RessourcesWeb étape #{@step.id} : #{e.class} #{e.message}")
    []
  end

  # Une adresse de la recherche est une redirection : on lit où elle mène, sans la suivre plus loin
  def suivre(uri)
    url = LienLecteur.normaliser(uri)
    return nil unless url
    return url unless URI.parse(url).host == REDIRECTION

    page = LienLecteur.fetcher.call(URI.parse(url))
    page.location.present? && page.code.between?(300, 399) ? LienLecteur.normaliser(page.location) : nil
  rescue StandardError
    nil
  end

  def decrire(url)
    lecture = LienLecteur.lire(url)
    site = URI.parse(url).host.to_s.sub(/\A(www|m)\./, "").sub(/\Ayoutu\.be\z/, "youtube.com")
    Ressource.new(titre: lecture&.titre.presence, url: url, site: site, duree: lecture&.duree_label,
                  auteur: lecture&.auteur, recherche: false)
  end

  # Les trois plus variées, dans l'ordre de la recherche : d'abord des sites tous différents,
  # puis, s'il le faut, le même site (plusieurs vidéos YouTube) mais jamais la même chaîne ni le même sujet
  def choisir(ressources)
    # Les pages dont on a pu lire le titre passent devant ; les autres gardent un nom simple, leur site
    ressources = ressources.sort_by.with_index { |r, i| [r.titre ? 0 : 1, i] }
    ressources.each { |r| r.titre ||= "Une page de #{r.site}" }
    choisies = []
    [true, false].each do |sites_differents|
      ressources.each do |r|
        break if choisies.size == NOMBRE
        next if choisies.include?(r) || choisies.any? { |c| semblables?(c, r) }
        next if sites_differents && choisies.any? { |c| c.site == r.site }

        choisies << r
      end
    end
    choisies
  end

  # Même page, même chaîne ou même auteur, ou un titre qui dit la même chose. Les mots de l'étape et du défi ne comptent pas :
  # toutes les ressources en parlent, ce sont les autres mots qui disent si deux ressources se ressemblent.
  def semblables?(a, b)
    return true if a.url == b.url
    return true if a.auteur.present? && a.auteur.casecmp?(b.auteur.to_s)

    x = mots(a.titre) - mots_du_sujet
    y = mots(b.titre) - mots_du_sujet
    return false if x.empty? || y.empty?

    (x & y).size.to_f / [x.size, y.size].min >= 0.6
  end

  def mots_du_sujet
    @mots_du_sujet ||= mots(@step.title) | mots(@step.objective.title)
  end

  # Les mots porteurs d'un titre, sans accent, au singulier, sans les mots trop courants
  def mots(titre)
    ObjectifRecommande.normalize(titre).scan(/[a-z0-9]+/)
                      .map { |m| m.size > 3 ? m.sub(/[sx]\z/, "") : m }
                      .reject { |m| m.size < 3 || MOTS_VIDES.include?(m) }.to_set
  end

  # Des recherches de trois sortes, construites par l'app avec les mots de l'étape : toujours valables, sans coût
  def recherches
    q = CGI.escape(@step.title.to_s.squish.first(120))
    [
      Ressource.new(titre: "Chercher une vidéo sur YouTube", url: "https://www.youtube.com/results?search_query=#{q}", site: "youtube.com", recherche: true),
      Ressource.new(titre: "Chercher un article sur le web", url: "https://www.google.com/search?q=#{q}", site: "google.com", recherche: true),
      Ressource.new(titre: "Chercher des images et des schémas", url: "https://www.google.com/search?tbm=isch&q=#{q}", site: "google.com", recherche: true)
    ]
  end
end
