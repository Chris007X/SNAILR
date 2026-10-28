require "test_helper"

class SpiralLayoutTest < ActiveSupport::TestCase
  FakeStep = Struct.new(:position, :done)

  def steps(done_positions = [])
    (1..5).map { |n| FakeStep.new(n, done_positions.include?(n)) }
  end

  test "sans étape faite, l'étape 1 est en cours dans le plus grand carré" do
    layout = SpiralLayout.new(steps.shuffle)

    assert_equal 1, layout.current.position
    assert_equal [1, 2, 3, 4, 5], layout.placements.map { |step, _| step.position }
    assert_equal [5, 3, 2, 1, 1], layout.placements.map { |_, slot| slot.size }
  end

  test "après deux étapes faites, l'étape 3 est en cours et les faites vont en dernier" do
    layout = SpiralLayout.new(steps([1, 2]))

    assert_equal 3, layout.current.position
    assert_equal [3, 4, 5, 2, 1], layout.placements.map { |step, _| step.position }
    assert_equal "en cours", layout.state_of(layout.current)
    assert_equal "faite", layout.state_of(layout.ordered.last)
    assert_equal "à venir", layout.state_of(layout.ordered[1])
  end

  test "quand tout est fait, la dernière étape occupe le plus grand carré" do
    layout = SpiralLayout.new(steps([1, 2, 3, 4, 5]))

    assert_nil layout.current
    assert_equal [5, 4, 3, 2, 1], layout.placements.map { |step, _| step.position }
  end
end
