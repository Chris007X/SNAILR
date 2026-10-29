# Des ressources réelles trouvées sur le web pour une étape (29 octobre) : un tuto, une vidéo, un article.
# Gemini cherche avec Google Search ; l'app ne garde que les adresses rendues par la recherche, jamais une adresse écrite
# par le modèle, les suit jusqu'à la page réelle et en lit le titre (et la durée d'une vidéo). Gardées en cache pour tout
# le monde, par défi et par étape. Sans résultat, ou sans modèle : des liens de recherche, toujours valables, sans coût.
class RessourcesWeb
  Ressource = Struct.new(:titre, :url, :site, :duree, :recherche, keyword_init: true)

  MAX = 3
  REDIRECTION = "vertexaisearch.cloud.google.com"
  PROMPT = <<~PROMPT
    Trouve sur le web trois ressources en français, de préférence des vidéos courtes de tutoriel, sinon des articles clairs,
    pour aider une personne à réaliser cette étape de son défi. Une ligne par ressource : son titre et son site.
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
      key = "ressources/v1/#{Digest::SHA1.hexdigest("#{ObjectifRecommande.normalize(step.objective.title)}|#{ObjectifRecommande.normalize(step.title)}")}"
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

  def call
    trouvees = @factory == :aucun ? [] : chercher
    trouvees + recherches(trouvees.empty? ? 2 : 1)
  end

  private

  # Une recherche Google par Gemini ; seules comptent les sources qu'elle rend, suivies jusqu'à leur page
  def chercher
    chat = @factory.call.with_params(tools: [{ google_search: {} }])
    message = chat.ask("#{PROMPT}\nDéfi : #{@step.objective.title}\nÉtape : #{@step.title}")
    body = message.raw.respond_to?(:body) ? message.raw.body : message.raw
    chunks = body.is_a?(Hash) ? Array(body.dig("candidates", 0, "groundingMetadata", "groundingChunks")) : []
    uris = chunks.filter_map { |c| c.dig("web", "uri") }.uniq.first(6)
    urls = uris.map { |uri| Thread.new { suivre(uri) } }.map(&:value).compact.uniq { |u| u.sub(%r{/\z}, "") }.first(MAX)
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
    site = URI.parse(url).host.to_s.sub(/\Awww\./, "")
    Ressource.new(titre: lecture&.titre.presence || site, url: url, site: site, duree: lecture&.duree_label, recherche: false)
  end

  # Des liens de recherche construits par l'app, avec les mots de l'étape
  def recherches(nombre)
    q = CGI.escape(@step.title.to_s.squish.first(120))
    [
      Ressource.new(titre: "Chercher une vidéo sur YouTube", url: "https://www.youtube.com/results?search_query=#{q}", site: "youtube.com", recherche: true),
      Ressource.new(titre: "Chercher sur le web", url: "https://www.google.com/search?q=#{q}", site: "google.com", recherche: true)
    ].first(nombre)
  end
end
