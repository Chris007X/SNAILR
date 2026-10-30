require "test_helper"

# Le mode nuit (30 octobre) : fond noir mat et texte blanc par défaut ; le thème clair se choisit dans Compte,
# se force par « ?theme= » pour les démos, et le thème est noté dans l'ouverture de session.
class ThemeUiTest < ActionDispatch::IntegrationTest
  test "par défaut, le thème est la nuit, sans tirage au sort, et l'ouverture de session le note" do
    get bienvenue_path
    user = User.last
    assert_nil user.theme_ui
    assert_equal "nuit", user.theme
    assert_select "html.theme-nuit"
    assert_select "body[data-theme-ui=nuit]"
    assert_select "meta[name=theme-color][content=?]", "#121214"
    assert_equal "nuit", Event.where(name: "session_ouverte", user: user).last.properties["theme"]
  end

  test "l'interrupteur « Mode nuit » de Compte est allumé par défaut, passe en clair, et revient en nuit" do
    passer_bienvenue(majeur: true)
    user = User.last

    get compte_path
    assert_select "label.setting .setting-title", "Mode nuit"
    assert_select "input[type=checkbox][name='user[theme_ui]'][value=nuit][checked]"

    patch compte_path, params: { user: { majeur: "1", theme_ui: "clair" } }
    assert_redirected_to compte_path
    assert_equal "clair", user.reload.theme_ui
    follow_redirect!
    assert_select "html.theme-nuit", 0
    assert_select "input[type=checkbox][name='user[theme_ui]'][value=nuit]:not([checked])"

    patch compte_path, params: { user: { majeur: "1", theme_ui: "nuit" } }
    assert_equal "nuit", user.reload.theme_ui
    follow_redirect!
    assert_select "html.theme-nuit"
  end

  test "« ?theme=clair » et « ?theme=nuit » règlent le thème pour une démo ; un thème inconnu est ignoré" do
    get bienvenue_path(theme: "clair")
    user = User.last
    assert_equal "clair", user.reload.theme_ui
    assert_select "html.theme-nuit", 0

    get bienvenue_path
    assert_select "html.theme-nuit", 0, "le thème reste sans le paramètre"

    get bienvenue_path(theme: "violet")
    assert_equal "clair", user.reload.theme_ui

    get bienvenue_path(theme: "nuit")
    assert_select "html.theme-nuit"
  end

  test "les indicateurs se comparent par thème, les personnes sans choix comptent en nuit" do
    User.create!(anonymous_token: SecureRandom.uuid, theme_ui: "nuit")
    User.create!(anonymous_token: SecureRandom.uuid, theme_ui: "clair")
    User.create!(anonymous_token: SecureRandom.uuid)

    resultats = Indicators.par_theme
    assert_equal %w[clair nuit], resultats.keys
    assert_equal User.where(theme_ui: [nil, "nuit"]).count, resultats["nuit"]["Personnes"]
    assert_equal 1, resultats["clair"]["Personnes"]
  end
end
