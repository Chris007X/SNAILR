require "test_helper"

# Sous-étapes (US11)
class SubstepsJobTest < ActiveJob::TestCase
  class FakeSplitter
    class << self
      attr_accessor :result, :asked, :instructions
    end

    def initialize(title, instructions: nil)
      self.class.asked = title
      self.class.instructions = instructions
    end

    def call = self.class.result
  end

  setup do
    @user = User.create!(anonymous_token: SecureRandom.uuid)
    @objective = @user.objectives.create!(title: "Apprendre le piano", status: :in_progress)
    @step = @objective.steps.create!(position: 2, title: "Jouer la gamme de do à deux mains", kind: "action", duration_min: 30)
    SubstepsJob.splitter_class = FakeSplitter
  end

  teardown do
    SubstepsJob.splitter_class = ObjectiveSplitter
  end

  def substeps
    (1..5).map { |n| { position: n, title: "Jouer la sous-gamme numéro #{n}", duration_min: 5, kind: n.odd? ? "action" : "lecture" } }
  end

  test "cinq sous-étapes sont créées sous l'étape, qui passe à « ready »" do
    FakeSplitter.result = ObjectiveSplitter::Result.new(steps: substeps, attempts: 1, raw: "[]")

    SubstepsJob.perform_now(@step.id)

    assert_match "Étape à découper : Jouer la gamme de do à deux mains (30 minutes)", FakeSplitter.asked
    assert_match "5 sous-étapes", FakeSplitter.instructions
    @step.reload
    assert @step.substeps_ready?
    assert_equal 5, @step.substeps.count
    assert_equal @objective, @step.substeps.first.objective
    assert_equal 5, @objective.top_steps.count + 4, "les sous-étapes ne comptent pas dans la spirale"
    assert_equal 1, @objective.top_steps.count
    assert_equal "action", @step.substeps.sorted.first.kind
  end

  test "un échec marque l'étape « failed » sans sous-étape" do
    FakeSplitter.result = ObjectiveSplitter::Result.new(steps: nil, attempts: 2, raw: "?", error: "réponse illisible")

    SubstepsJob.perform_now(@step.id)

    assert_equal "failed", @step.reload.substeps_status
    assert_equal 0, @step.substeps.count
  end

  test "une sous-étape ne peut pas être redécoupée (profondeur 2)" do
    sub = @step.substeps.create!(objective: @objective, position: 1, title: "Jouer do-ré-mi lentement")

    assert_not sub.splittable?
    assert_raises(ActiveRecord::RecordInvalid) do
      sub.substeps.create!(objective: @objective, position: 1, title: "Encore plus petit")
    end
  end
end
