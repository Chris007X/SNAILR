require "test_helper"

class ScoringTest < ActiveSupport::TestCase
  setup do
    @user = User.create!(anonymous_token: SecureRandom.uuid, variante: "B")
    @objective = @user.objectives.create!(title: "Apprendre le piano", status: :in_progress)
    @steps = (1..5).map { |n| @objective.steps.create!(position: n, title: "Jouer la gamme numéro #{n}") }
  end

  test "le barème croît avec le numéro de l'étape et double sur l'objectif principal" do
    assert_equal 10, Scoring.points_for(@steps[0])
    assert_equal 50, Scoring.points_for(@steps[4])

    @objective.make_principal!
    assert_equal 20, Scoring.points_for(@steps[0].reload)
    assert_equal 100, Scoring.points_for(@steps[4].reload)
  end

  test "les paliers sont nommés et le nombre reste disponible" do
    assert_equal "Au départ", Scoring.tier_label(0)
    assert_equal "Palier 1 : premier pas", Scoring.tier_label(10)
    assert_equal "Palier 2 : en route", Scoring.tier_label(60)
    assert_equal "Palier 5 : arrivé", Scoring.tier_label(300)
    assert_equal "1 point", Scoring.points_label(1)
    assert_equal "60 points", Scoring.points_label(60)
  end

  test "les badges tombent à 1, 3 et 5 étapes faites" do
    assert_equal [], Scoring.badges_for(0)
    assert_equal ["Première étape faite"], Scoring.badges_for(2)
    assert_equal ["Première étape faite", "Trois étapes faites", "Cinq étapes faites"], Scoring.badges_for(5)
  end

  test "l'attribution ajoute au total, note l'étape et enregistre l'événement" do
    @objective.make_principal!
    @steps[0].complete!

    result = Scoring.award!(@user, @steps[0].reload)

    assert_equal 20, result[:gagnes]
    assert_equal 20, result[:total]
    assert_equal "Palier 1 : premier pas", result[:palier_label]
    assert_equal "Première étape faite", result[:badge]
    assert_equal 20, @user.reload.total_xp
    assert_equal 20, @steps[0].reload.xp_reward

    event = Event.find_by(name: "points_gagnes")
    assert_equal 20, event.properties["points"]
    assert_equal true, event.properties["objectif_principal"]
  end
end
