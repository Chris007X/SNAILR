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

  test "proposer un défi est réservé aux majeurs, depuis Mes défis ; voter se fait dans Explorer, et au seuil le défi entre dans le catalogue" do
    get objectives_path
    assert_select "#soumettre:not([open]) .card-title", "Proposer un défi"
    assert_select "#soumettre select[name='proposition[kind]']", 0, "plus de choix défi / étape"
    assert_select "#soumettre .note", /réservé aux personnes de 18 ans/
    get explorer_path
    assert_select "#explorer-propositions", 0, "rien à voter : pas de volet"

    post propositions_path, params: { proposition: { title: "Apprendre à jongler", categorie: "bouger", kind: "defi" } }
    assert_redirected_to objectives_path(anchor: "soumettre")
    assert_equal 0, Proposition.count, "une personne mineure ne propose pas"

    @user.update!(majeur: true)
    post propositions_path, params: { proposition: { title: "Apprendre à jongler", categorie: "bouger", kind: "defi" } }
    proposition = Proposition.last
    assert_equal 1, proposition.votes_count, "qui propose vote"
    assert_equal "en_vote", proposition.status

    follow_redirect!
    assert_select "#soumettre[open] .propositions-miennes li", /Apprendre à jongler · 1 vote, encore 9/
    assert_select "#soumettre .vote-button", 0, "les votes ne sont pas dans Mes défis"

    get explorer_path
    assert_select "#explorer-propositions .explorer-count", "1"
    assert_select "#proposition-#{proposition.id} .list-title", "Apprendre à jongler"
    assert_select "#proposition-#{proposition.id} .list-meta", /Bouger · encore 9 votes/
    assert_select "#proposition-#{proposition.id} .vote-button.is-voted .vote-count", "1"
    assert_select "#soumettre", 0, "proposer vit dans Mes défis"

    # Mon second vote retire le premier, et je reste dans Explorer
    post vote_proposition_path(proposition)
    assert_redirected_to explorer_path(anchor: "proposition-#{proposition.id}")
    assert_equal 0, proposition.reload.votes_count

    # Neuf autres personnes, puis moi : dix voix, acceptée, dans la catégorie Bouger
    9.times { |i| proposition.votes.create!(user: User.create!(anonymous_token: "votant-#{i}")) }
    proposition.update!(votes_count: proposition.votes.count)
    post vote_proposition_path(proposition)
    assert proposition.reload.acceptee?
    assert_redirected_to explorer_path(anchor: "explorer-bouger")
    get explorer_path
    assert_select "#explorer-propositions", 0, "plus rien à voter"
    assert_select "#explorer-list-bouger .explorer-item", { text: "Apprendre à jongler", count: 1 }
    assert_select "form[action=?] input[name=source][value=communaute]", objectives_path
    get objectives_path
    assert_select ".propositions-miennes li", /Apprendre à jongler · dans Explorer/

    assert_equal "proposition_soumise", Event.where(name: "proposition_soumise").last.name
    assert Event.where(name: "proposition_votee").last.properties["acceptee"]
  end
end
