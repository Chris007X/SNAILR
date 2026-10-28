require "test_helper"

class ObjectivesControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  test "la saisie est accessible sans compte et crée un visiteur anonyme" do
    assert_difference("User.count", 1) do
      get new_objective_path
    end

    assert_response :success
    assert_select "label", "Mon objectif, en une phrase"
    assert_select "button[type=submit]", "Découper"
    assert User.last.anonymous?
    assert cookies[:snailr_uid].present?
  end

  test "le visiteur est reconnu à sa deuxième visite" do
    get new_objective_path
    assert_no_difference("User.count") do
      get new_objective_path
    end
  end

  test "un objectif vide affiche une erreur à côté du champ" do
    assert_no_difference("Objective.count") do
      post objectives_path, params: { objective: { title: "   " } }
    end

    assert_response :unprocessable_entity
    assert_select "#objective-title-error", text: "Écrivez votre objectif en une phrase"
    assert_select "textarea[aria-invalid=true]"
  end

  test "un objectif de plus de 200 caractères est refusé" do
    post objectives_path, params: { objective: { title: "a" * 201 } }

    assert_response :unprocessable_entity
    assert_select "#objective-title-error", text: "200 caractères au plus"
  end

  test "au retour, la racine ouvre la spirale de l'objectif principal en cours" do
    get root_path
    assert_response :success
    assert_select "h1", "Un objectif trop gros ? On commence petit."

    objective = User.last.objectives.create!(title: "Apprendre le piano", status: :in_progress)
    objective.make_principal!

    get root_path
    assert_redirected_to objective_path(objective)
  end

  test "quand le principal est terminé, la racine propose un autre objectif" do
    get root_path
    objective = User.last.objectives.create!(title: "Apprendre le piano", status: :completed)
    objective.make_principal!

    get root_path
    assert_response :success
    assert_select ".completed-note", "Objectif terminé. Un autre ?"
  end

  test "un nouvel objectif devient le principal à la place de l'ancien" do
    get root_path
    first = User.last.objectives.create!(title: "Courir", status: :in_progress)
    first.make_principal!

    post objectives_path, params: { objective: { title: "Apprendre le piano" } }

    assert Objective.last.principal
    assert_not first.reload.principal
    assert_equal 1, User.last.objectives.principal.count
  end

  test "un objectif valide est créé puis découpé en tâche de fond" do
    assert_enqueued_with(job: LlmResponseJob) do
      post objectives_path, params: { objective: { title: "  Apprendre le piano  " } }
    end

    objective = Objective.last
    assert_equal "Apprendre le piano", objective.title
    assert objective.user.anonymous?
    assert_redirected_to objective_path(objective)
  end
end
