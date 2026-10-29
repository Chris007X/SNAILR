require "test_helper"

class StepShrinkerTest < ActiveSupport::TestCase
  FakeChat = ObjectiveSplitterTest::FakeChat

  setup do
    user = User.create!(anonymous_token: SecureRandom.uuid)
    objective = user.objectives.create!(title: "Apprendre le piano")
    @step = objective.steps.create!(position: 1, title: "Jouer la gamme de do à deux mains", duration_min: 30, kind: "action")
  end

  SMALL = { etape: { type: "action", intitule: "Placer la main droite sur do-ré-mi", duree_min: 10 } }.to_json

  test "une étape de 15 minutes au plus est acceptée au premier essai" do
    chat = FakeChat.new(SMALL)
    result = StepShrinker.new(@step, chat: chat).call

    assert result.success?
    assert_equal 1, result.attempts
    assert_equal({ title: "Placer la main droite sur do-ré-mi", duration_min: 10, kind: "action" }, result.step)
    assert_match "Jouer la gamme de do à deux mains (30 minutes)", chat.asked.first
  end

  test "une étape encore trop longue déclenche un second essai" do
    too_long = { etape: { type: "action", intitule: "Jouer la gamme de do pendant vingt minutes", duree_min: 20 } }.to_json
    chat = FakeChat.new(too_long, SMALL)
    result = StepShrinker.new(@step, chat: chat).call

    assert result.success?
    assert_equal 2, result.attempts
  end

  test "deux réponses fausses donnent une erreur" do
    bad = { etape: { type: "lecture", intitule: "Lire trois pages sur la clé de sol", duree_min: 5 } }.to_json
    result = StepShrinker.new(@step, chat: FakeChat.new("rien", bad)).call

    assert_not result.success?
    assert_match "type lecture", result.error
  end
end
