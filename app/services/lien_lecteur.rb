require "net/http"
require "resolv"
require "ipaddr"

# Lit ce qu'une page dit d'elle-même (29 octobre) : son titre, sa description, et sa durée quand c'est une vidéo.
# Jamais le texte entier, jamais une adresse privée. Une page illisible n'est pas une faute : on garde le lien tel quel.
# YouTube, Vimeo et Loom répondent par oEmbed (titre, et durée pour Vimeo et Loom) ; les autres par leurs balises.
class LienLecteur
  Lecture = Struct.new(:url, :titre, :description, :duree_s, :auteur, :lue, keyword_init: true) do
    def lue? = lue == true

    def duree_label
      return nil unless duree_s.to_i.positive?

      m, s = duree_s.to_i.divmod(60)
      m.positive? ? "#{m} min #{format('%02d', s)}" : "#{s} s"
    end

    # Ce que l'app dit au modèle : jamais plus que le titre, la description et la durée
    def resume
      return "Lien donné : #{url} (page illisible pour l'app)" unless lue?

      [
        "Lien donné : #{url}",
        (titre.present? ? "Page : « #{titre} »" : nil),
        (description.present? ? "Description : #{description}" : nil),
        (duree_label ? "Durée : #{duree_label}" : nil)
      ].compact.join(" · ")
    end
  end

  Page = Struct.new(:code, :content_type, :body, :location, keyword_init: true)

  MAX_BYTES = 256 * 1024
  MAX_REDIRECTS = 3
  TIMEOUT_S = 3
  OEMBED = {
    /\A(www\.)?(youtube\.com|youtu\.be|m\.youtube\.com)\z/ => "https://www.youtube.com/oembed?format=json&url=",
    /\A(www\.|player\.)?vimeo\.com\z/ => "https://vimeo.com/api/oembed.json?url=",
    /\A(www\.)?loom\.com\z/ => "https://www.loom.com/v1/oembed?format=json&url="
  }.freeze

  class << self
    # Dans les tests, un faux lecteur de pages prend la place du réseau
    def avec(fetcher)
      previous = @fetcher
      @fetcher = fetcher
      yield
    ensure
      @fetcher = previous
    end

    def fetcher
      @fetcher || method(:fetch)
    end

    # Une adresse valable : http ou https, un hôte public. Sinon nil.
    def normaliser(url)
      uri = URI.parse(url.to_s.strip)
      return nil unless uri.is_a?(URI::HTTP) && uri.host.present?

      uri.to_s
    rescue URI::InvalidURIError
      nil
    end

    def lire(url)
      normalised = normaliser(url)
      return nil unless normalised

      new(normalised).lire
    end

    # Le réseau, en vrai : une requête GET, courte, sans suivre les redirections (la boucle le fait, en revérifiant l'hôte)
    def fetch(uri)
      raise "adresse privée" unless public_host?(uri.host)

      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = uri.scheme == "https"
      http.open_timeout = TIMEOUT_S
      http.read_timeout = TIMEOUT_S
      request = Net::HTTP::Get.new(uri.request_uri, { "User-Agent" => "SnailR/1 (lecteur de titres)", "Accept" => "text/html, application/json" })
      body = +""
      response = http.request(request) do |res|
        res.read_body do |chunk|
          body << chunk
          break if body.bytesize > MAX_BYTES
        end
      end
      Page.new(code: response.code.to_i, content_type: response["content-type"].to_s, body: body.byteslice(0, MAX_BYTES), location: response["location"])
    end

    # Jamais une adresse de la machine ou du réseau interne (SSRF)
    def public_host?(host)
      addresses = Resolv.getaddresses(host.to_s)
      return false if addresses.empty?

      addresses.all? do |a|
        ip = IPAddr.new(a)
        !(ip.private? || ip.loopback? || ip.link_local? || ip == IPAddr.new("0.0.0.0") || (ip.ipv4? && ip.to_s.start_with?("169.254.")))
      end
    rescue IPAddr::Error, ArgumentError
      false
    end
  end

  def initialize(url)
    @url = url
  end

  def lire
    uri = URI.parse(@url)
    oembed = self.class::OEMBED.find { |pattern, _| uri.host.to_s.downcase.match?(pattern) }&.last
    page = oembed ? get(URI.parse(oembed + URI.encode_www_form_component(@url))) : get(uri)
    return Lecture.new(url: @url, lue: false) unless page && page.code == 200

    oembed || page.content_type.include?("json") ? depuis_oembed(page) : depuis_html(page)
  rescue StandardError => e
    Rails.logger.info("LienLecteur #{@url} : #{e.class} #{e.message}")
    Lecture.new(url: @url, lue: false)
  end

  private

  # Suit au plus trois redirections, l'hôte revérifié à chaque saut par le lecteur
  def get(uri)
    MAX_REDIRECTS.times do
      page = self.class.fetcher.call(uri)
      return page unless page.code.between?(300, 399) && page.location.present?

      uri = URI.join(uri.to_s, page.location)
      return nil unless uri.is_a?(URI::HTTP)
    end
    nil
  end

  def depuis_oembed(page)
    data = JSON.parse(page.body)
    Lecture.new(url: @url, titre: propre(data["title"]), description: propre(data["description"] || data["author_name"]),
                duree_s: data["duration"].to_i, auteur: propre(data["author_name"]), lue: true)
  end

  def depuis_html(page)
    doc = Nokogiri::HTML(page.body)
    meta = ->(name) { doc.at_css("meta[property='#{name}'], meta[name='#{name}']")&.[]("content") }
    titre = propre(meta.call("og:title") || doc.at_css("title")&.text)
    description = propre(meta.call("description") || meta.call("og:description"))
    duree = meta.call("video:duration") || meta.call("og:video:duration")
    auteur = propre(meta.call("author") || meta.call("og:site_name"))
    Lecture.new(url: @url, titre: titre, description: description, duree_s: duree.to_i, auteur: auteur, lue: true)
  end

  def propre(text)
    text.to_s.squish.first(200).presence
  end
end
