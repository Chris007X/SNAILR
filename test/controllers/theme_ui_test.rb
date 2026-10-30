require "test_helper"

# Le mode nuit (30 octobre) : thème clair par défaut, « nuit » (fond noir mat, texte blanc) choisi dans Compte,
# forçable par « ?theme= » pour les démos, et noté dans l'ouverture de session.
class ThemeUiTest < ActionDispatch::IntegrationTest
  test "par défaut, le thème est clair, sans tirage au sort, et l'ouverture de session le note" do
    get bienvenue_path
    user = User.last
    assert_nil user.theme_ui
    assert_equal "clair", user.theme
    assert_select "html.theme-nuit", 0
    assert_select "body[data-theme-ui=clair]"
    assert_equal "clair", Event.where(name: "session_ouverte", user: user).last.properties["theme"]
  end

  test "l'interrupteur « Mode nuit » de Compte passe en nuit, et revient en clair" do
    passer_bienvenue(majeur: true)
    user = User.last

    get compte_path
    assert_select "label.setting .setting-title", "Mode nuit"
    assert_select "input[type=checkbox][name='user[theme_ui]'][value=nuit]:not([checked])"

    patch compte_path, params: { user: { majeur: "1", theme_ui: "nuit" } }
    assert_redirected_to compte_path
    assert_equal "nuit", user.reload.theme_ui
    follow_redirect!
    assert_select "html.theme-nuit"
    assert_select "meta[name=theme-color][content=?]", "#121214"
    assert_select "input[type=checkbox][name='user[theme_ui]'][checked]"

    patch compte_path, params: { user: { majeur: "1", theme_ui: "clair" } }
    assert_equal "clair", user.reload.theme_ui
    follow_redirect!
    assert_select "html.theme-nuit", 0
  end

  test "« ?theme=nuit » et « ?theme=clair » règlent le thème pour une démo ; un thème inconnu est ignoré" do
    get bienvenue_path(theme: "nuit")
    user = User.last
    assert_equal "nuit", user.reload.theme_ui
    assert_select "html.theme-nuit"

    get bienvenue_path
    assert_select "html.theme-nuit", 1, "le thème reste sans le paramètre"

    get bienvenue_path(theme: "violet")
    assert_equal "nuit", user.reload.theme_ui

    get bienvenue_path(theme: "clair")
    assert_select "html.theme-nuit", 0
  end

  test "les indicateurs se comparent par thème, les personnes sans choix comptent en clair" do
    User.create!(anonymous_token: SecureRandom.uuid, theme_ui: "nuit")
    User.create!(anonymous_token: SecureRandom.uuid, theme_ui: "clair")
    User.create!(anonymous_token: SecureRandom.uuid)

    resultats = Indicators.par_theme
    assert_equal %w[clair nuit], resultats.keys
    assert_equal User.where(theme_ui: [nil, "clair"]).count, resultats["clair"]["Personnes"]
    assert_equal 1, resultats["nuit"]["Personnes"]
  end
end
