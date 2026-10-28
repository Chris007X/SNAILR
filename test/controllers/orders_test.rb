require "test_helper"

# Ordre des étapes (US23)
class OrdersTest < ActionDispatch::IntegrationTest
  setup do
    get root_path
    @objective = User.last.objectives.create!(title: "Apprendre le piano", status: :in_progress)
    @objective.make_principal!
    @steps = (1..5).map do |n|
      @objective.steps.create!(position: n, title: "Jouer la gamme numéro #{n}", duration_min: n == 3 ? 45 : 10, kind: "action")
    end
    @steps[0].complete!
  end

  def titles
    @objective.top_steps.sorted.pluck(:title)
  end

  test "la fenêtre Tout le chemin mène à l'écran Ordre, où seules les étapes non faites bougent" do
    get objective_path(@objective)
    assert_select "#overviewModal a[href=?]", ordre_objective_path(@objective), text: "Changer l'ordre"

    get ordre_objective_path(@objective)
    assert_response :success
    assert_select ".screen-kicker", "Ordre des étapes"
    assert_select ".order-row.is-done .order-actions", 0, "une étape faite n'a pas de bouton"
    assert_select ".order-row:not(.is-done) .order-actions", 4
    assert_select "form[action*='direction=up'] button[disabled]", 1, "la première non faite ne monte pas"
    assert_select "form[action*='direction=down'] button[disabled]", 1, "la dernière ne descend pas"

    # Descendre l'étape 2 : elle passe en 3, l'étape 3 (45 min) devient l'étape en cours
    patch ordre_objective_path(@objective, step_id: @steps[1].id, direction: "down")
    assert_redirected_to ordre_objective_path(@objective)
    assert_equal ["Jouer la gamme numéro 1", "Jouer la gamme numéro 3", "Jouer la gamme numéro 2", "Jouer la gamme numéro 4", "Jouer la gamme numéro 5"], titles
    assert_equal @steps[2], @objective.reload.current_step
    assert_equal "descendre", Event.find_by(name: "ordre_modifie").properties["sens"]

    follow_redirect!
    assert_select ".card-title", "Cette étape fait 45 minutes. On la coupe en deux ?"
    assert_select "form[action=?] button", shrink_step_path(@steps[2]), text: "Trop gros"

    # Remonter l'étape 2 : plus de message
    patch ordre_objective_path(@objective, step_id: @steps[1].id, direction: "up")
    assert_equal @steps[1], @objective.reload.current_step
    follow_redirect!
    assert_select ".card-title", { text: /On la coupe en deux/, count: 0 }

    # Une étape faite ne bouge pas, et l'ordre ne la traverse jamais
    patch ordre_objective_path(@objective, step_id: @steps[0].id, direction: "down")
    assert_equal "Jouer la gamme numéro 1", titles.first
    patch ordre_objective_path(@objective, step_id: @steps[1].id, direction: "up")
    assert_equal "Jouer la gamme numéro 1", titles.first, "monter la première non faite ne fait rien"
  end

  test "« Trop gros » depuis l'écran Ordre coupe l'étape et revient sur l'écran" do
    patch ordre_objective_path(@objective, step_id: @steps[1].id, direction: "down")
    StepsControllerTest::FakeShrinker.result = StepShrinker::Result.new(step: { title: "Jouer la gamme numéro 3 une seule fois", duration_min: 10, kind: "action" }, attempts: 1, raw: "{}")
    StepsController.shrinker_class = StepsControllerTest::FakeShrinker

    post shrink_step_path(@steps[2])

    assert_redirected_to ordre_objective_path(@objective)
    assert_equal "Jouer la gamme numéro 3 une seule fois", @objective.reload.current_step.title
    assert_equal 6, @objective.top_steps.count
  ensure
    StepsController.shrinker_class = StepShrinker
  end
end
