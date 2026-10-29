require "test_helper"

# Explorer et partage anonyme (US15)
class ExplorerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    get root_path
    @user = User.last
    @user.update!(majeur: true)
    @mine = @user.objectives.create!(title: "Apprendre le piano", status: :in_progress)

    other = User.create!(anonymous_token: SecureRandom.uuid, email: "autre@exemple.fr", majeur: true)
    other.objectives.create!(title: "Courir un semi-marathon", status: :in_progress, partage: true, categorie: "bouger")
    other.objectives.create!(title: "Défi gardé pour soi", status: :in_progress, partage: false)
    minor = User.create!(anonymous_token: SecureRandom.uuid, majeur: false)
    minor.objectives.create!(title: "Défi d'une personne mineure", status: :in_progress, partage: true)
  end

  test "plus de bouton « Proposer dans Explorer » dans Mes défis (29 octobre) ; la route reste, jamais pour une personne mineure" do
    get objectives_path
    assert_select ".btn-share", 0

    patch toggle_share_objective_path(@mine)
    assert_redirected_to objectives_path
    assert @mine.reload.partage

    @user.update!(majeur: false)
    patch toggle_share_objective_path(@mine)
    assert @mine.reload.partage, "aucun changement pour une personne mineure"
  end

  test "Explorer montre les défis proposés et ceux partagés par d'autres, jamais ceux d'une personne mineure ni les miens" do
    @mine.update!(partage: true)

    get explorer_path
    assert_response :success
    assert_select ".screen-kicker", "Explorer"
    assert_select "input#objective-search[role=combobox]"
    assert_select "#explorer-list-apprendre .explorer-item", { text: "Apprendre le piano", count: 1 }, "le défi recommandé par l'app"
    assert_select "#explorer-partages", 0, "plus de volet « Partagés par d'autres personnes »"
    assert_select "#explorer-list-une .explorer-item", { text: "Courir un semi-marathon", count: 1 }, "partagé par un adulte : dans les tendances"
    assert_select ".explorer-item", { text: "Défi gardé pour soi", count: 0 }
    assert_select ".explorer-item", { text: "Défi d'une personne mineure", count: 0 }

    get accueil_path
    assert_select "a[href=?]", explorer_path, text: "Tout explorer"

    get recherche_path(q: "semi"), headers: { "Accept" => "application/json" }
    shared = response.parsed_body["objectifs"].find { |o| o["texte"] == "Courir un semi-marathon" }
    assert_equal "utilisateurs", shared["source"]
    assert_equal "Partagé par quelqu'un", shared["categorie_nom"]
  end

  test "choisir un défi partagé lance le découpage normal avec la source utilisateurs" do
    assert_enqueued_with(job: LlmResponseJob) do
      post objectives_path, params: { objective: { title: "Courir un semi-marathon", categorie: "bouger" }, source: "utilisateurs" }
    end
    objective = Objective.last
    assert_equal "Courir un semi-marathon", objective.title
    assert_equal "bouger", objective.categorie
    assert_equal "utilisateurs", Event.find_by(name: "objectif_recommande_choisi").properties["source"]
  end

  test "Explorer : les défis à la une sans monnaie, le volet des défis soutenus, douze défis par catégorie, plus de propositions à voter" do
    @user.update!(majeur: false)
    other = User.create!(anonymous_token: SecureRandom.uuid)
    2.times { other.objectives.create!(title: "Courir 5 kilomètres sans m'arrêter", status: :in_progress, categorie: "bouger") }
    other.objectives.create!(title: "Apprendre le piano", status: :completed, categorie: "apprendre")

    get explorer_path
    assert_response :success
    une = css_select("#explorer-list-une .explorer-item").map(&:text)
    assert_equal ["Apprendre le piano", "Courir 5 kilomètres sans m'arrêter", "Courir un semi-marathon"], une,
                 "deux choix chacun pour le piano (le mien et un autre) et la course : le piano, déjà terminé une fois, passe devant"
    assert_select ".points-badge", 0, "plus de monnaie affichée"
    assert_select "#explorer-soutenus-block", 0, "mineur : pas de défis soutenus"
    assert_select "#explorer-list-bouger .explorer-item", 12
    assert_select ".search-partner", 0
    assert_select "#explorer-propositions", 0, "plus de « Proposés par des gens, à voter » (30 octobre)"
    assert_select ".vote-button", 0

    @user.update!(majeur: true)
    get explorer_path
    assert_select "#explorer-list-soutenus .explorer-item", 12
    assert_select "#explorer-list-une .search-partner.soutien[href=?]", partenaire_path("foulee"), 1
    assert_select "#explorer-list-bouger .search-partner.soutien", 2, "deux défis soutenus dans Bouger, pas douze"
    assert_select "#explorer-list-bouger .soutien-nom", { text: "Foulée", count: 2 }
    assert_select "#explorer-list-apprendre .search-partner.soutien[href=?]", partenaire_path("clavier-et-co"), 2
  end
end
