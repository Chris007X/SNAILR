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
    other.objectives.create!(title: "Objectif gardé pour soi", status: :in_progress, partage: false)
    minor = User.create!(anonymous_token: SecureRandom.uuid, majeur: false)
    minor.objectives.create!(title: "Objectif d'une personne mineure", status: :in_progress, partage: true)
  end

  test "partager un objectif depuis Mes objectifs, jamais pour une personne mineure" do
    get objectives_path
    assert_select ".btn-share[aria-pressed=false]", "Proposer dans Explorer"

    patch toggle_share_objective_path(@mine)
    assert_redirected_to objectives_path
    assert @mine.reload.partage
    get objectives_path
    assert_select ".btn-share[aria-pressed=true]", "Retirer d'Explorer"

    @user.update!(majeur: false)
    get objectives_path
    assert_select ".btn-share", 0
    patch toggle_share_objective_path(@mine)
    assert @mine.reload.partage, "aucun changement pour une personne mineure"
  end

  test "Explorer montre les objectifs proposés et ceux partagés par d'autres, jamais ceux d'une personne mineure ni les miens" do
    @mine.update!(partage: true)

    get explorer_path
    assert_response :success
    assert_select ".screen-kicker", "Explorer"
    assert_select "input#objective-search[role=combobox]"
    assert_select "#explorer-list-apprendre .explorer-item", { text: "Apprendre le piano", count: 1 }, "l'objectif recommandé par l'app"
    assert_select "#explorer-list-partages .explorer-item", { text: "Apprendre le piano", count: 0 }, "pas ma copie partagée"
    assert_select ".explorer-item", "Courir un semi-marathon"
    assert_select ".explorer-item", { text: "Objectif gardé pour soi", count: 0 }
    assert_select ".explorer-item", { text: "Objectif d'une personne mineure", count: 0 }
    assert_select "form[action=?] input[name=source][value=utilisateurs]", objectives_path

    get accueil_path
    assert_select "a[href=?]", explorer_path, text: "Tout explorer"

    get recherche_path(q: "semi"), headers: { "Accept" => "application/json" }
    shared = response.parsed_body["objectifs"].find { |o| o["texte"] == "Courir un semi-marathon" }
    assert_equal "utilisateurs", shared["source"]
    assert_equal "Partagé par quelqu'un", shared["categorie_nom"]
  end

  test "choisir un objectif partagé lance le découpage normal avec la source utilisateurs" do
    assert_enqueued_with(job: LlmResponseJob) do
      post objectives_path, params: { objective: { title: "Courir un semi-marathon", categorie: "bouger" }, source: "utilisateurs" }
    end
    objective = Objective.last
    assert_equal "Courir un semi-marathon", objective.title
    assert_equal "bouger", objective.categorie
    assert_equal "utilisateurs", Event.find_by(name: "objectif_recommande_choisi").properties["source"]
  end
end
