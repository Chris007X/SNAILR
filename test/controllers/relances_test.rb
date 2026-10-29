require "test_helper"

# Écran Relance et liens en un geste (US07)
class RelancesTest < ActionDispatch::IntegrationTest
  test "la relance se règle dans Compte, qui demande un e-mail, un jour et une heure" do
    get objectives_path
    assert_select ".tabbar-item[href=?]", compte_path

    get relance_path
    assert_redirected_to compte_path(anchor: "relance")

    get compte_path
    assert_response :success
    assert_select "#relance .card-title", "Quand voulez-vous être relancé ?"
    assert_select ".chip--radio", 7
    assert_select "select.select option", 17

    patch relance_path, params: { user: { email: "", relance_jour: 2, relance_heure: 19 } }
    assert_response :unprocessable_entity
    assert_select "#relance-email-error", "Indiquez un e-mail pour recevoir la relance"

    patch relance_path, params: { user: { email: "nadia@exemple.fr", relance_jour: 2, relance_heure: 19 } }
    assert_redirected_to compte_path(anchor: "relance")
    user = User.last
    assert user.relance_ready?
    assert_equal 2, user.relance_jour
    assert_equal 19, user.relance_heure
    assert_equal({ "jour" => 2, "heure" => 19 }, Event.find_by(name: "relance_choisie").properties)
    assert Event.find_by(name: "email_laisse")

    follow_redirect!
    assert_select ".notice", /le mardi à 19 h/

    delete relance_path
    assert_not User.last.reload.relance_active
  end

  test "les liens de l'e-mail agissent en un geste et remettent le visiteur sur son chemin" do
    user = User.create!(anonymous_token: SecureRandom.uuid, email: "nadia@exemple.fr", relance_active: true)
    objective = user.objectives.create!(title: "Apprendre le piano", status: :in_progress)
    objective.make_principal!
    step = objective.steps.create!(position: 1, title: "Jouer la gamme de do")
    objective.steps.create!(position: 2, title: "Lire la clé de sol")
    token = user.relance_token!

    get relance_link_path(token: token, action_name: "fait")
    assert_redirected_to root_path
    assert step.reload.done

    follow_redirect!
    assert_redirected_to objective_path(objective), "la racine rouvre la spirale de ce visiteur"

    # « Trop gros » depuis l'e-mail coupe l'étape en cours tout de suite (US19)
    StepsControllerTest::FakeShrinker.result = StepShrinker::Result.new(step: { title: "Ouvrir le livre à la page de la clé de sol", duration_min: 5, kind: "action" }, attempts: 1, raw: "{}")
    StepsController.shrinker_class = StepsControllerTest::FakeShrinker
    get relance_link_path(token: token, action_name: "trop_gros")
    assert_redirected_to root_path
    assert_equal "Ouvrir le livre à la page de la clé de sol", objective.reload.current_step.title
    assert_equal 3, objective.top_steps.count
    StepsController.shrinker_class = StepShrinker

    get relance_link_path(token: token, action_name: "stop")
    assert_response :success
    assert_select ".card-title", "Vous ne recevrez plus de relance."
    assert_not user.reload.relance_active

    get relance_link_path(token: "inconnu", action_name: "fait")
    assert_response :not_found
  end
end
