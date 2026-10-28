require "test_helper"

class StepsControllerTest < ActionDispatch::IntegrationTest
  setup do
    get new_objective_path
    @objective = User.last.objectives.create!(title: "Apprendre le piano", status: :in_progress)
    @steps = (1..5).map do |n|
      @objective.steps.create!(position: n, title: "Jouer la gamme numéro #{n}", duration_min: 10, kind: "action")
    end
  end

  def complete(step)
    patch mark_step_as_done_step_path(step), headers: { "Accept" => "application/json" }
  end

  test "« C'est fait » valide l'étape en cours et désigne la suivante" do
    complete(@steps[0])

    assert_response :success
    body = response.parsed_body
    assert_equal 1, body["done_count"]
    assert_equal 20, body["progress"]
    assert_equal @steps[1].id, body["next_step_id"]
    assert_not body["completed"]
    assert @steps[0].reload.done
    assert_not_nil @steps[0].done_at
    assert_equal 20, @objective.reload.progress
  end

  test "une étape qui n'est pas en cours ne peut pas être validée" do
    complete(@steps[2])

    assert_response :unprocessable_entity
    assert_not @steps[2].reload.done
  end

  test "valider la dernière étape termine l'objectif" do
    @steps.first(4).each(&:complete!)

    complete(@steps[4])

    assert_response :success
    assert response.parsed_body["completed"]
    assert_nil response.parsed_body["next_step_id"]
    assert @objective.reload.completed?
    assert_equal 100, @objective.progress
  end

  test "l'étape d'un autre visiteur est refusée" do
    other = User.create!(anonymous_token: SecureRandom.uuid)
    objective = other.objectives.create!(title: "Courir", status: :in_progress)
    step = objective.steps.create!(position: 1, title: "Marcher dix minutes")

    complete(step)

    assert_response :forbidden
  end

  test "la spirale n'offre « C'est fait » que sur l'étape en cours" do
    @steps[0].complete!

    get objective_path(@objective)

    assert_select ".btn-complete", 4
    assert_select ".btn-complete:not([hidden])", 1
    assert_select ".btn-complete:not([hidden])[data-step-id=?]", @steps[1].id.to_s
    assert_select ".spiral-closing[hidden]", "Rien d'autre à faire aujourd'hui."
    assert_select ".progress-label", "1 sur 5 étapes"
  end
end
