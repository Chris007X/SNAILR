require "test_helper"

# Le tracé de la spirale (30 octobre) : pendant que l'IA découpe le défi, la spirale de l'écran suivant se trace déjà, sans phrases ;
# la spirale finie reprend le même trait grâce à la même horloge (même clé), au lieu de repartir du centre.
class TraceSpiraleTest < ActionDispatch::IntegrationTest
  test "l'attente du découpage trace la spirale et ses cinq étapes, sans phrases à l'écran" do
    passer_bienvenue
    objective = User.last.objectives.create!(title: "Jongler avec trois balles", status: :in_progress)

    get objective_path(objective)
    assert_select ".spiral-loading" do
      assert_select ".spiral-attente[data-controller=spiral][data-spiral-attente-value=true][data-spiral-cle-value=?]", "defi-#{objective.id}"
      assert_select "#spiral-container canvas#spiral-canvas", 1
      assert_select ".visually-hidden[role=status]", "Je prépare vos étapes"
      assert_select ".loading-text[hidden]", 1
      assert_select ".loading-sub", 0
    end
    assert_equal [1, 2, 3, 4, 5], JSON.parse(css_select("#spiral-container").first["data-steps"]).map { |s| s["position"] }
    assert_no_match "Je cherche votre première étape", response.body
    assert_no_match "Une dizaine de secondes", response.body
  end

  test "la spirale finie garde l'horloge de l'attente" do
    passer_bienvenue
    objective = User.last.objectives.create!(title: "Jongler avec trois balles", status: :in_progress)
    objective.steps.create!(position: 1, title: "Lancer une balle d'une main à l'autre")

    get objective_path(objective)
    assert_select ".spiral-loading", 0
    assert_select ".spiral-wrap[data-spiral-cle-value=?]", "defi-#{objective.id}"
  end
end
