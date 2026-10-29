require "test_helper"
require_relative "objective_splitter_test"

# « Votre parcours » (29 octobre) : écrit à partir des comptes rendus de la personne, sinon à partir des dates
class BilanRedacteurTest < ActiveSupport::TestCase
  FakeChat = ObjectiveSplitterTest::FakeChat

  setup do
    user = User.create!(anonymous_token: SecureRandom.uuid)
    @objective = user.objectives.create!(title: "Courir 5 kilomètres sans m'arrêter", categorie: "bouger", status: :in_progress)
    (1..3).each do |n|
      step = @objective.steps.create!(position: n, title: "Sortie #{n}", done: true, done_at: Time.zone.parse("2026-10-2#{n} 10:00"))
      step.reponses.create!(contenus: ["Sortie #{n} au parc, #{10 * n} minutes"], verdict: "acceptee", lien_titre: (n == 3 ? "Ma trace" : nil))
    end
  end

  test "le modèle reçoit le défi et les comptes rendus, et son texte devient le parcours" do
    chat = FakeChat.new("Vous avez commencé par dix minutes au parc, puis vingt, puis trente.")
    texte = BilanRedacteur.avec(chat) { BilanRedacteur.new(@objective).call }

    assert_equal "Vous avez commencé par dix minutes au parc, puis vingt, puis trente.", texte
    assert_match "Défi : Courir 5 kilomètres sans m'arrêter", chat.asked.first
    assert_match "Étape 1 « Sortie 1 » : Sortie 1 au parc, 10 minutes", chat.asked.first
    assert_match "Étape 3 « Sortie 3 » : Sortie 3 au parc, 30 minutes (lien : « Ma trace »)", chat.asked.first
  end

  test "un parcours trop long s'arrête à la fin d'une phrase" do
    long = ("Vous avez couru au parc, puis encore un peu. " * 30).strip
    texte = BilanRedacteur.avec(FakeChat.new(long)) { BilanRedacteur.new(@objective).call }
    assert texte.length <= BilanRedacteur::MAX
    assert texte.end_with?("."), texte.last(30)
  end

  test "un texte vide, interdit ou avec une adresse, une panne, ou pas de modèle : les dates suffisent" do
    repli = "3 étapes faites, du mercredi 21 octobre au vendredi 23 octobre."
    assert_equal repli, BilanRedacteur.avec(FakeChat.new("")) { BilanRedacteur.new(@objective).call }
    assert_equal repli, BilanRedacteur.avec(FakeChat.new("C'était mauvais au début.")) { BilanRedacteur.new(@objective).call }
    assert_equal repli, BilanRedacteur.avec(FakeChat.new("Voir https://exemple.fr")) { BilanRedacteur.new(@objective).call }
    assert_equal repli, BilanRedacteur.new(@objective, chat: Object.new).call, "un chat sans with_instructions : la panne donne le repli"
    assert_equal repli, BilanRedacteur.new(@objective).call, "désactivé dans les tests"

    @objective.steps.destroy_all
    assert_equal "0 étape faite.", BilanRedacteur.new(@objective).call
  end

  test "terminer! pose le trophée de la catégorie, le parcours et la date, une seule fois" do
    @objective.update!(status: :completed)
    BilanRedacteur.avec(FakeChat.new("Trois sorties au parc, de plus en plus longues.")) { @objective.terminer! }
    assert_equal "Trophée Mouvement", @objective.trophee
    assert_equal "🏃", @objective.trophee_emoji
    assert_equal "Trois sorties au parc, de plus en plus longues.", @objective.bilan
    assert @objective.termine_at.present?

    BilanRedacteur.avec(FakeChat.new("Autre chose")) { @objective.terminer! }
    assert_equal "Trois sorties au parc, de plus en plus longues.", @objective.bilan, "une seule fois"
    assert @objective.prouve?
  end
end
