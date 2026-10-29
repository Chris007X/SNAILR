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

  test "les sources de la recherche sont suivies jusqu'à la vraie page, qui donne son titre et sa durée" do
    redirections = %w[a b a c d].map { |id| "https://vertexaisearch.cloud.google.com/grounding-api-redirect/#{id}" }
    reseau = lambda do |uri|
      case uri.host
      when "vertexaisearch.cloud.google.com"
        id = uri.path.split("/").last
        id == "d" ? page(code: 404) : page(code: 302, location: "https://www.youtube.com/watch?v=#{id}")
      when "www.youtube.com"
        id = CGI.unescape(uri.query.to_s)[/v=(\w+)/, 1]
        page(type: "application/json", body: { title: "Accord de Mi mineur (#{id})", duration: 245 }.to_json)
      end
    end
    chat = FakeGroundedChat.new(redirections)

    ressources = LienLecteur.avec(reseau) { RessourcesWeb.new(@step, factory: -> { chat }).call }

    assert_equal({ tools: [{ google_search: {} }] }, chat.params, "la recherche Google est demandée")
    assert_match "Étape : Former l'accord de Mi mineur", chat.asked.first
    trouvees = ressources.reject(&:recherche)
    assert_equal 3, trouvees.size, "trois au plus, sans doublon, sans la redirection cassée"
    assert_equal %w[https://www.youtube.com/watch?v=a https://www.youtube.com/watch?v=b https://www.youtube.com/watch?v=c], trouvees.map(&:url)
    assert_equal "Accord de Mi mineur (a)", trouvees.first.titre
    assert_equal "youtube.com", trouvees.first.site
    assert_equal "4 min 05", trouvees.first.duree
    assert_equal ["Chercher une vidéo sur YouTube"], ressources.select(&:recherche).map(&:titre), "un lien de recherche en plus"
  end

  test "sans modèle, sans source ou en cas de panne : des liens de recherche avec les mots de l'étape" do
    ressources = RessourcesWeb.new(@step).call
    assert ressources.all?(&:recherche)
    assert_equal "https://www.youtube.com/results?search_query=Former+l%27accord+de+Mi+mineur+sur+le+manche+de+votre+guitare", ressources.first.url
    assert_match %r{\Ahttps://www\.google\.com/search\?q=Former}, ressources.last.url

    assert RessourcesWeb.new(@step, factory: -> { FakeGroundedChat.new([]) }).call.all?(&:recherche)
    panne = -> { raise "réseau" }
    assert_equal 2, RessourcesWeb.new(@step, factory: panne).call.size
  end

  test "une adresse écrite par le modèle hors de la recherche n'est jamais gardée telle quelle si elle n'est pas web" do
    chat = FakeGroundedChat.new(["javascript:alert(1)", "ftp://exemple.fr/x"])
    ressources = LienLecteur.avec(->(_uri) { page(code: 404) }) { RessourcesWeb.new(@step, factory: -> { chat }).call }
    assert ressources.all?(&:recherche)
  end
end
