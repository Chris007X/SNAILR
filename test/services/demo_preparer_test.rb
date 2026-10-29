require "test_helper"

# Le compte de démonstration (29 octobre) : relançable, à part, prêt à présenter
class DemoPreparerTest < ActiveSupport::TestCase
  test "prépare un compte majeur avec un défi à l'étape 2 et un défi soutenu à 4 sur 5, et donne le lien qui l'ouvre" do
    autre = User.create!(anonymous_token: SecureRandom.uuid)
    autre.objectives.create!(title: "Mon défi à moi", status: :in_progress)

    resultat = DemoPreparer.call(host: "localhost:3000")
    user = resultat.user
    assert user.majeur?
    assert user.onboarded_at.present?
    assert_equal 2, user.objectives.count
    piano = user.objectives.find_by(title: "Apprendre le piano")
    assert piano.principal?
    assert_equal 1, piano.top_steps.where(done: true).count
    assert_equal 2, piano.current_step.position
    courir = user.objectives.find_by(title: "Courir 5 kilomètres sans m'arrêter")
    assert_equal 4, courir.top_steps.where(done: true).count
    assert courir.top_steps.where(done: true).all?(&:prouvee?), "chaque étape faite a son compte rendu : le cadeau se débloque en direct"
    assert_equal 5, courir.current_step.position
    assert_equal "Foulée", MarquePartenaire.pour_defi(courir.title).nom
    assert_match %r{\Ahttp://localhost:3000/r/.+/ouvrir\z}, resultat.lien

    # Relancé : le compte est remis à neuf, les autres comptes ne bougent pas
    DemoPreparer.call(host: "localhost:3000")
    assert_equal 2, User.find_by(anonymous_token: DemoPreparer::TOKEN).objectives.count
    assert_equal 1, autre.objectives.count
  end
end
