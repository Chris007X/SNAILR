require "test_helper"

class StepTest < ActiveSupport::TestCase
  setup do
    user = User.create!(anonymous_token: SecureRandom.uuid)
    @objective = user.objectives.create!(title: "Apprendre le piano")
    @step = @objective.steps.create!(position: 1, title: "Jouer la gamme de do")
  end

  test "une étape faite ne peut pas être annulée" do
    @step.complete!

    @step.done = false
    assert_not @step.valid?
    assert_includes @step.errors[:done], "ne peut pas être annulée"

    @step.reload
    @step.done_at = nil
    assert_not @step.valid?
  end

  test "l'étape en cours est la première non faite" do
    second = @objective.steps.create!(position: 2, title: "Lire la clé de sol")

    assert @step.current?
    assert_not second.current?

    @step.complete!
    assert second.current?
  end
end
