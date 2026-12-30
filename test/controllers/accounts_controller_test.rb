require "test_helper"

# Interrupteur A ou B (US12)
class AccountsControllerTest < ActionDispatch::IntegrationTest
  test "arrivée directe sur l'accueil, majeur par défaut ; l'entrée reste joignable à la main" do
    get root_path
    assert_response :success, "une nouvelle personne arrive directement sur l'accueil (30 déc. 2026)"
    assert_select "h1.home-title"
    assert User.last.majeur?, "majeur par défaut, sans question d'âge"

    get bienvenue_path
    assert_response :success
    assert_select ".welcome-step", "1 sur 2"
    assert_select ".tabbar", 0, "pas de barre d'onglets avant d'être dans l'app"
    assert_select "a[href=?]", bienvenue_path(etape: 2), text: "Continuer"

    get bienvenue_path(etape: 2)
    assert_select ".welcome-text", "Avez-vous 18 ans ou plus ?"
    assert_select "form[action=?] button", bienvenue_path, text: "Oui, 18 ans ou plus"

    post bienvenue_path, params: { majeur: "1" }
    assert_redirected_to accueil_path
    user = User.last.reload
    assert user.majeur?
    assert user.onboarded_at.present?
    assert_equal "B", user.variant, "points et paliers pour une personne majeure"
    assert Event.find_by(name: "bienvenue_terminee").properties["majeur"]

    get root_path
    assert_response :success, "plus d'entrée ensuite"
    assert_select "h1.home-title"
  end

  test "« Pas encore » : la version sans points, et l'entrée ne revient pas" do
    post bienvenue_path, params: { majeur: "0" }
    user = User.last.reload
    assert user.mineur?
    assert_equal "A", user.variant
    get accueil_path
    assert_response :success
  end

  test "un lien partagé avec un défi déjà écrit saute l'entrée" do
    get accueil_path(objectif: "Apprendre le piano")
    assert_response :success
    assert_select "input#objective-search[value=?]", "Apprendre le piano"
  end

  test "?version=A reste possible pour les essais, jamais B pour une personne mineure" do
    passer_bienvenue(majeur: true)
    assert_equal "B", User.last.reload.variant

    get root_path(version: "a")
    assert_equal "A", User.last.reload.variante

    get root_path(version: "B")
    User.last.update!(majeur: false)
    assert_equal "A", User.last.reload.variant, "jamais B pour une personne mineure"
  end

  test "la page Compte règle l'âge, plus la version" do
    passer_bienvenue(majeur: false)
    get compte_path
    assert_response :success
    assert_select ".screen-kicker", "Mon compte"
    assert_select "input[name='user[variante]']", 0, "plus d'interrupteur A/B"

    patch compte_path, params: { user: { majeur: "1" } }
    assert_redirected_to compte_path
    assert_equal "B", User.last.reload.variant

    patch compte_path, params: { user: { majeur: "0" } }
    assert User.last.reload.mineur?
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
