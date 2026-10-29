require "test_helper"

class IndicatorsTest < ActiveSupport::TestCase
  setup do
    @user = User.create!(anonymous_token: SecureRandom.uuid)
  end

  test "sans donnée, les indicateurs sont vides sans erreur" do
    values = Indicators.compute

    assert_equal 5, values.size
    assert values.values.all?(&:nil?)
  end

  test "taux avec et sans intention (US21)" do
    objective = @user.objectives.create!(title: "Apprendre le piano", created_at: 10.days.ago)
    with = objective.steps.create!(position: 1, title: "Jouer la gamme de do")
    Intention.create!(step: with, place: "salon", created_at: 9.days.ago)
    with.update!(done: true, done_at: 8.days.ago)
    objective.steps.create!(position: 2, title: "Lire la clé de sol")

    values = Indicators.compute
    assert_in_delta 1.0, values["Étapes terminées avec intention"], 0.001
    assert_in_delta 0.0, values["Étapes terminées sans intention"], 0.001
  end

  test "retour à 7 jours : une session entre J+5 et J+9 compte" do
    revenu = @user
    parti = User.create!(anonymous_token: SecureRandom.uuid)
    [revenu, parti].each { |u| Event.create!(user: u, name: "session_ouverte", created_at: 12.days.ago) }
    Event.create!(user: revenu, name: "session_ouverte", created_at: 6.days.ago)

    assert_in_delta 0.5, Indicators.compute["Retour à 7 jours"], 0.001
  end

  test "taux d'étapes terminées : seules les étapes en cours depuis 7 jours comptent" do
    objective = @user.objectives.create!(title: "Apprendre le piano", created_at: 10.days.ago)
    s1 = objective.steps.create!(position: 1, title: "Jouer la gamme de do")
    objective.steps.create!(position: 2, title: "Lire la clé de sol")
    objective.steps.create!(position: 3, title: "Jouer à deux mains")
    s1.update!(done: true, done_at: 9.days.ago)

    # Étape 1 : en cours depuis 10 jours, faite. Étape 2 : en cours depuis 9 jours, pas faite.
    # Étape 3 : pas encore en cours. Donc 1 sur 2.
    assert_in_delta 0.5, Indicators.compute["Taux d'étapes terminées"], 0.001
  end

  test "durée médiane de session : les sessions de 5 secondes ou moins sont ignorées" do
    [3, 20, 60, 100].each do |s|
      Event.create!(user: @user, name: "session_fermee", properties: { duree_s: s })
    end

    assert_equal 60, Indicators.compute["Durée médiane de session (s)"]
  end
end
