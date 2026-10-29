require "test_helper"

# Interrupteur A ou B (US12)
class AccountsControllerTest < ActionDispatch::IntegrationTest
  test "tout le monde démarre en version A" do
    get root_path

    assert_equal "A", User.last.variant
    assert_equal "A", Event.find_by(name: "session_ouverte").properties["variante"]
  end

  test "?version=B bascule le visiteur en B, servie seulement s'il a certifié avoir 18 ans ou plus" do
    get root_path(version: "B")

    assert_equal "B", User.last.reload.variante
    assert_equal "A", User.last.variant, "sans la case 18 ans ou plus, la version A est servie"
    assert_equal "A", Event.find_by(name: "session_ouverte").properties["variante"]

    User.last.update!(majeur: true)
    assert_equal "B", User.last.reload.variant

    get root_path(version: "a")
    assert_equal "A", User.last.reload.variante
  end

  test "la page Compte change la version et la minorité" do
    get compte_path
    assert_response :success
    assert_select ".screen-kicker", "Compte"

    patch compte_path, params: { user: { variante: "B", majeur: "1" } }
    assert_redirected_to compte_path
    assert_equal "B", User.last.variant

    patch compte_path, params: { user: { variante: "B", majeur: "0" } }
    assert User.last.mineur?
    assert_equal "A", User.last.variant, "jamais B pour une personne mineure"
  end

  test "la spirale porte la variante servie" do
    get root_path(version: "B")
    User.last.update!(majeur: true)
    objective = User.last.objectives.create!(title: "Apprendre le piano", status: :in_progress)
    objective.steps.create!(position: 1, title: "Jouer la gamme de do")

    get objective_path(objective)
    assert_select ".screen[data-variant=B]"
  end
end
