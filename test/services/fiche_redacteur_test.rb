require "test_helper"
require_relative "objective_splitter_test"

# La fiche de l'app (29 octobre) : écrite d'après l'intitulé, jamais inventée, gardée pour tout le monde
class FicheRedacteurTest < ActiveSupport::TestCase
  FakeChat = ObjectiveSplitterTest::FakeChat

  setup do
    user = User.create!(anonymous_token: SecureRandom.uuid)
    objective = user.objectives.create!(title: "Parler espagnol en voyage", status: :in_progress)
    @lecture = objective.steps.create!(position: 3, title: "Lire une fiche de vocabulaire contenant les vingt phrases clés pour commander au restaurant", kind: "lecture", duration_min: 20)
    @action = objective.steps.create!(position: 1, title: "Marcher dix minutes", kind: "action", duration_min: 10)
  end

  test "une lecture ou une fiche, une liste, des phrases : l'app peut écrire le support ; une action non" do
    assert @lecture.fiche_possible?
    assert @action.fiche_possible? == false
    assert Step.new(kind: "action", title: "Écrire la liste de courses de la semaine").fiche_possible?
    appli = Step.new(kind: "action", title: "Télécharger une application gratuite d'apprentissage de l'espagnol")
    assert appli.fiche_possible?
    assert appli.applications?
    assert_not @lecture.applications?
    assert_not Step.new(kind: "reponse", title: "Lister trois phrases").fiche_possible?
  end

  test "le texte du modèle devient la fiche, nettoyé ligne par ligne ; NON, une adresse ou un mot interdit donnent rien" do
    chat = FakeChat.new("- Una mesa para dos, por favor — Une table pour deux, s'il vous plaît !\n\n2. La cuenta, por favor — L'addition, s'il vous plaît\n")
    fiche = FicheRedacteur.new(@lecture, chat: chat).call
    assert_equal "Una mesa para dos, por favor — Une table pour deux, s'il vous plaît\nLa cuenta, por favor — L'addition, s'il vous plaît", fiche
    assert_match "Étape : Lire une fiche de vocabulaire", chat.asked.first

    assert_nil FicheRedacteur.new(@lecture, chat: FakeChat.new("NON")).call
    assert_nil FicheRedacteur.new(@lecture, chat: FakeChat.new("Voir https://exemple.fr/fiche")).call
    assert_nil FicheRedacteur.new(@lecture, chat: FakeChat.new("")).call
    assert_nil FicheRedacteur.new(@lecture).call, "désactivé dans les tests"
  end
end
