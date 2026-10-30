require "test_helper"

# Tutos et ressources (29 octobre) : seules les adresses rendues par la recherche, suivies jusqu'à la vraie page ;
# sinon des liens de recherche
class RessourcesWebTest < ActiveSupport::TestCase
  # Un faux chat qui rend, comme Gemini avec Google Search, des sources sous forme de redirections
  class FakeGroundedChat
    Reply = Struct.new(:content, :raw)
    attr_reader :params, :asked

    def initialize(uris)
      @uris = uris
      @asked = []
    end

    def with_params(**params)
      @params = params
      self
    end

    def ask(prompt)
      @asked << prompt
      chunks = @uris.map { |u| { "web" => { "uri" => u, "title" => "youtube.com" } } }
      Reply.new("Trois tutos…", { "candidates" => [{ "groundingMetadata" => { "groundingChunks" => chunks } }] })
    end
  end

  setup do
    user = User.create!(anonymous_token: SecureRandom.uuid)
    objective = user.objectives.create!(title: "Apprendre la guitare", status: :in_progress)
    @step = objective.steps.create!(position: 2, title: "Former l'accord de Mi mineur sur le manche de votre guitare", kind: "action", duration_min: 10)
  end

  def page(code: 200, body: "", type: "text/html", location: nil)
    LienLecteur::Page.new(code: code, content_type: type, body: body, location: location)
  end

  # Un faux réseau : les redirections de la recherche mènent à des vidéos YouTube et à un article ; « d » est cassée
  RESEAU = lambda do |uri|
    videos = {
      "a" => { title: "L'accord de Mi mineur, facile et indispensable", author_name: "MyGuitare", duration: 245 },
      "b" => { title: "Accord de Mi mineur : facile et indispensable !", author_name: "MyGuitare" },
      "c" => { title: "Guitare débutant : les accords faciles (Mi mineur)", author_name: "imusic-school" }
    }
    page = ->(code: 200, body: "", type: "text/html", location: nil) { LienLecteur::Page.new(code: code, content_type: type, body: body, location: location) }
    case uri.host
    when "vertexaisearch.cloud.google.com"
      id = uri.path.split("/").last
      cible = { "a" => "https://www.youtube.com/watch?v=a", "b" => "https://www.youtube.com/watch?v=b", "c" => "https://youtu.be/c",
                "g" => "https://guitalaya.com/comment-jouer-mi-mineur/" }[id]
      cible ? page.call(code: 302, location: cible) : page.call(code: 404)
    when "www.youtube.com"
      cible = CGI.unescape(uri.query.to_s)
      id = cible[/v=(\w+)/, 1] || cible[%r{youtu\.be/(\w+)}, 1]
      page.call(type: "application/json", body: videos.fetch(id).to_json)
    when "guitalaya.com"
      page.call(body: "<title>Comment jouer l'accord de Mi mineur à la guitare</title><meta name='author' content='Guitalaya'>")
    end
  end

  def redirections(*ids)
    ids.map { |id| "https://vertexaisearch.cloud.google.com/grounding-api-redirect/#{id}" }
  end

  test "trois ressources, toujours différentes : d'autres sites d'abord, jamais la même chaîne ni le même sujet (30 octobre)" do
    chat = FakeGroundedChat.new(redirections("a", "b", "a", "c", "g", "d"))
    ressources = LienLecteur.avec(RESEAU) { RessourcesWeb.new(@step, factory: -> { chat }).call }

    assert_equal({ tools: [{ google_search: {} }] }, chat.params, "la recherche Google est demandée")
    assert_match "Étape : Former l'accord de Mi mineur", chat.asked.first
    assert_match "variées", chat.asked.first
    assert_equal 3, ressources.size
    assert ressources.none?(&:recherche), "trois trouvées : pas de recherche en plus"
    assert_equal ["https://www.youtube.com/watch?v=a", "https://guitalaya.com/comment-jouer-mi-mineur/", "https://youtu.be/c"], ressources.map(&:url),
                 "la vidéo a, puis un autre site, puis une vidéo d'une autre chaîne ; b est écartée (même chaîne, même sujet)"
    assert_equal "L'accord de Mi mineur, facile et indispensable", ressources.first.titre
    assert_equal "youtube.com", ressources.first.site
    assert_equal "4 min 05", ressources.first.duree
    assert_equal "youtube.com", ressources.last.site, "youtu.be compte comme YouTube"
  end

  test "s'il en manque, des recherches de trois sortes complètent : toujours trois" do
    une = LienLecteur.avec(RESEAU) { RessourcesWeb.new(@step, factory: -> { FakeGroundedChat.new(redirections("a", "b", "d")) }).call }
    assert_equal 3, une.size
    assert_equal ["https://www.youtube.com/watch?v=a"], une.reject(&:recherche).map(&:url), "b, même chaîne que a, est écartée"
    assert_equal ["Chercher une vidéo sur YouTube", "Chercher un article sur le web"], une.select(&:recherche).map(&:titre)

    aucune = RessourcesWeb.new(@step).call
    assert_equal ["Chercher une vidéo sur YouTube", "Chercher un article sur le web", "Chercher des images et des schémas"], aucune.map(&:titre)
    assert_equal "https://www.youtube.com/results?search_query=Former+l%27accord+de+Mi+mineur+sur+le+manche+de+votre+guitare", aucune.first.url
    assert_match %r{\Ahttps://www\.google\.com/search\?tbm=isch&q=Former}, aucune.last.url

    assert_equal 3, RessourcesWeb.new(@step, factory: -> { FakeGroundedChat.new([]) }).call.size
    assert_equal 3, RessourcesWeb.new(@step, factory: -> { raise "réseau" }).call.size
  end

  test "une adresse qui n'est pas une page web n'est jamais gardée" do
    chat = FakeGroundedChat.new(["javascript:alert(1)", "ftp://exemple.fr/x"])
    ressources = LienLecteur.avec(->(_uri) { LienLecteur::Page.new(code: 404, content_type: "", body: "") }) { RessourcesWeb.new(@step, factory: -> { chat }).call }
    assert_equal 3, ressources.size
    assert ressources.all?(&:recherche)
  end
end
