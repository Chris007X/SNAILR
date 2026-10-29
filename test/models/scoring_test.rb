require "test_helper"

class ScoringTest < ActiveSupport::TestCase
  setup do
    @user = User.create!(anonymous_token: SecureRandom.uuid, variante: "B")
    @objective = @user.objectives.create!(title: "Apprendre le piano", status: :in_progress)
    @steps = (1..5).map { |n| @objective.steps.create!(position: n, title: "Jouer la gamme numéro #{n}") }
  end

  test "le barème croît avec le numéro de l'étape et double sur le défi principal" do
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
    assert_equal "Palier 4 : lancé", Scoring.tier_label(300)
    assert_equal "Palier 9 : tour complet", Scoring.tier_label(9999)
    assert_equal({ nom: "ça tient", reste: 90, progress: 0 }, Scoring.prochain(60))
    assert_equal 50, Scoring.prochain(105)[:progress]
    assert_nil Scoring.prochain(2500), "dernier palier"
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

  test "chaque étape garde ce qu'elle a rapporté : un badge à la 1re, 3e et 5e étape, un palier franchi (29 octobre)" do
    @steps[0].complete!
    result = Scoring.award!(@user, @steps[0].reload)
    assert_equal [{ "type" => "badge", "nom" => "Première étape faite" }, { "type" => "palier", "numero" => 1, "nom" => "premier pas" }], @steps[0].reload.recompenses
    assert_equal ["🏅 Badge : première étape faite", "⛰️ Palier 1 atteint : premier pas"], result[:recompenses]
    assert_equal({ nom: "en route", reste: 50, progress: 0 }, result[:prochain])

    @steps[1].complete!
    Scoring.award!(@user, @steps[1].reload)
    assert_equal [], @steps[1].reload.recompenses, "20 points de plus : 30, pas de nouveau palier, pas de badge à la 2e étape"

    @steps[2].complete!
    Scoring.award!(@user, @steps[2].reload, track: false)
    assert_equal ["Trois étapes faites", "en route"], @steps[2].reload.recompenses.map { |r| r["nom"] }
    assert_equal 60, @user.reload.total_xp
    assert_equal 2, Event.where(name: "points_gagnes").count, "sans mesure quand on le demande (compte de démo)"

    tableau = Scoring.tableau(@user)
    assert_equal 60, tableau[:total]
    assert_equal 2, tableau[:badges]
    assert_equal "Palier 2 : en route", tableau[:palier_label]
    assert_equal "Badge : trois étapes faites", Scoring.recompense_label("type" => "badge", "nom" => "Trois étapes faites")
    assert_equal "Cadeau Foulée débloqué", Scoring.recompense_label("type" => "cadeau", "nom" => "Foulée")
  end
end
