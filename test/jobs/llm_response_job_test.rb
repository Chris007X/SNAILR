require "test_helper"

class LlmResponseJobTest < ActiveJob::TestCase
  # Faux découpeur : renvoie le résultat préparé par le test.
  class FakeSplitter
    class << self
      attr_accessor :result
    end

    def initialize(_title)
      raise "ne doit pas être appelé" if self.class.result.nil?
    end

    def call = self.class.result
  end

  setup do
    @user = User.create!(anonymous_token: SecureRandom.uuid)
    @objective = @user.objectives.create!(title: "Apprendre le piano")
    LlmResponseJob.splitter_class = FakeSplitter
    FakeSplitter.result = nil
  end

  teardown do
    LlmResponseJob.splitter_class = ObjectiveSplitter
  end

  def steps
    (1..5).map do |n|
      { position: n, title: "Jouer la gamme numéro #{n}", duration_min: 10, kind: n.odd? ? "action" : "lecture" }
    end
  end

  test "un découpage réussi crée 5 étapes et passe l'objectif en cours" do
    FakeSplitter.result = ObjectiveSplitter::Result.new(steps: steps, attempts: 1, raw: "[]")

    LlmResponseJob.perform_now(@objective.id)

    @objective.reload
    assert_equal 5, @objective.steps.count
    assert @objective.in_progress?
    assert_equal 1, @objective.llm_attempts
    assert @objective.llm_duration_ms >= 0
    assert_equal "action", @objective.steps.sorted.first.kind
  end

  test "un découpage impossible marque l'objectif en échec sans créer d'étape" do
    FakeSplitter.result = ObjectiveSplitter::Result.new(steps: nil, attempts: 2, raw: "?", error: "réponse illisible")

    LlmResponseJob.perform_now(@objective.id)

    @objective.reload
    assert @objective.failed?
    assert_equal 0, @objective.steps.count
    assert_equal 2, @objective.llm_attempts
  end

  test "le job ne refait rien si les étapes existent déjà" do
    @objective.steps.create!(position: 1, title: "Déjà là")

    assert_nothing_raised { LlmResponseJob.perform_now(@objective.id) }
    assert_equal 1, @objective.steps.count
  end
end
