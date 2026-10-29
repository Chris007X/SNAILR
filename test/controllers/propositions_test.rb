require "test_helper"

# Explorer enrichi (29 octobre) : à la une, meilleurs gains, propositions et votes
class PropositionsTest < ActionDispatch::IntegrationTest
  setup do
    get root_path
    @user = User.last
  end

  test "Explorer : les défis à la une sans monnaie, le volet des défis soutenus, douze défis par catégorie" do
    other = User.create!(anonymous_token: SecureRandom.uuid)
    2.times { other.objectives.create!(title: "Courir 5 kilomètres sans m'arrêter", status: :in_progress, categorie: "bouger") }
    other.objectives.create!(title: "Apprendre le piano", status: :completed, categorie: "apprendre")

    get explorer_path
    assert_response :success
    assert_select ".card-text", { text: /objectifs proposés par SnailR/, count: 0 }, "l'ancien texte d'intro a disparu"
    une = css_select("#explorer-list-une .explorer-item").map(&:text)
    assert_equal ["Courir 5 kilomètres sans m'arrêter", "Apprendre le piano"], une
    assert_select ".points-badge", 0, "plus de monnaie affichée"
    assert_select "#explorer-gains", 0
    assert_select "#explorer-soutenus-block", 0, "mineur : pas de défis soutenus"
    assert_select "#explorer-list-bouger .explorer-item", 12
    assert_select ".search-partner", 0

    @user.update!(majeur: true)
    get explorer_path
    assert_select "#explorer-list-soutenus .explorer-item", 12
    assert_select "#explorer-list-une .search-partner.soutien[href=?]", partenaire_path("foulee"), 1
    assert_select "#explorer-list-bouger .search-partner.soutien", 2, "deux défis soutenus dans Bouger, pas douze"
    assert_select "#explorer-list-bouger .soutien-nom", { text: "Foulée", count: 2 }
    assert_select "#explorer-list-apprendre .search-partner.soutien[href=?]", partenaire_path("clavier-et-co"), 2
  end

  test "soumettre un défi est réservé aux majeurs, voter est ouvert, et au seuil la proposition entre dans Explorer ; tout se fait depuis Mes défis" do
    post propositions_path, params: { proposition: { title: "Apprendre à jongler", categorie: "bouger", kind: "defi" } }
    assert_redirected_to objectives_path(anchor: "soumettre")
    assert_equal 0, Proposition.count, "une personne mineure ne soumet pas"

    @user.update!(majeur: true)
    post propositions_path, params: { proposition: { title: "Apprendre à jongler", categorie: "bouger", kind: "defi" } }
    proposition = Proposition.last
    assert_equal 1, proposition.votes_count, "qui propose vote"
    assert_equal "en_vote", proposition.status

    get objectives_path
    assert_select "#proposition-#{proposition.id} .list-title", "Apprendre à jongler"
    assert_select "#proposition-#{proposition.id} .list-meta", /Défi · Bouger · encore 9 votes/
    assert_select "#proposition-#{proposition.id} .vote-button.is-voted .vote-count", "1"

    # Mon second vote retire le premier
    post vote_proposition_path(proposition)
    assert_equal 0, proposition.reload.votes_count

    # Neuf autres personnes, puis moi : dix voix, acceptée, dans la catégorie Bouger
    9.times { |i| proposition.votes.create!(user: User.create!(anonymous_token: "votant-#{i}")) }
    proposition.update!(votes_count: proposition.votes.count)
    post vote_proposition_path(proposition)
    assert proposition.reload.acceptee?
    get objectives_path
    assert_select "#proposition-#{proposition.id}", 0, "plus dans la liste des votes"
    get explorer_path
    assert_select "#soumettre", 0, "soumettre vit dans Mes défis"
    assert_select "#explorer-list-bouger .explorer-item", { text: "Apprendre à jongler", count: 1 }
    assert_select "form[action=?] input[name=source][value=communaute]", objectives_path

    assert_equal "proposition_soumise", Event.where(name: "proposition_soumise").last.name
    assert Event.where(name: "proposition_votee").last.properties["acceptee"]
  end
end
