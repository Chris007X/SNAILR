require "test_helper"
require_relative "objective_splitter_test"

# Les questions de « C'est fait » pour le catalogue (29 octobre) : un appel par défi, hors ligne
class QuestionsRedacteurTest < ActiveSupport::TestCase
  FakeChat = ObjectiveSplitterTest::FakeChat

  ETAPES = [
    { "numero" => 1, "type" => "action", "intitule" => "Télécharger une application de piano" },
    { "numero" => 2, "type" => "reponse", "intitule" => "Lister trois raisons", "champs" => ["Raison 1"] },
    { "numero" => 3, "type" => "lecture", "intitule" => "Lire une fiche sur le clavier" }
  ].freeze

  test "les étapes qui ne sont pas de type réponse reçoivent trois questions bien formées" do
    chat = FakeChat.new({ "1" => ["Quelle application avez-vous installée ?", "Combien de temps l'avez-vous essayée !", "Qu'en pensez-vous ?"],
                          "3" => ["Court", "Deux"] }.to_json)
    questions = QuestionsRedacteur.new("Apprendre le piano", ETAPES, chat: chat).call

    assert_equal ["Quelle application avez-vous installée ?", "Combien de temps l'avez-vous essayée", "Qu'en pensez-vous ?"], questions[1]
    assert_nil questions[3], "mal formées : écartées"
    assert_match "1. Télécharger une application de piano (action)", chat.asked.first
    assert_no_match "Lister trois raisons", chat.asked.first, "une étape réponse a déjà ses champs"
  end

  test "une réponse illisible donne nil, un défi sans étape à questionner donne un résultat vide" do
    assert_nil QuestionsRedacteur.new("Apprendre le piano", ETAPES, chat: FakeChat.new("pas du json")).call
    assert_equal({}, QuestionsRedacteur.new("Apprendre le piano", [ETAPES[1]], chat: FakeChat.new("")).call)
  end

  test "le catalogue pose les questions écrites, et celles du type à défaut" do
    entree = { "titre" => "Apprendre le piano", "categorie" => "apprendre", "etapes" => [
      { "numero" => 1, "type" => "action", "intitule" => "Télécharger une application de piano", "duree_min" => 10, "questions" => ["Q1 ?", "Q2 ?", "Q3 ?"] },
      { "numero" => 2, "type" => "lecture", "intitule" => "Lire une fiche sur le clavier", "duree_min" => 15 }
    ] }
    CatalogueDecoupe.avec({ "apprendre le piano" => entree }) do
      etapes = CatalogueDecoupe.pour("Apprendre le piano")
      assert_equal ["Q1 ?", "Q2 ?", "Q3 ?"], etapes[0][:champs]
      assert_nil etapes[1][:champs]
      user = User.create!(anonymous_token: SecureRandom.uuid)
      objective = user.objectives.create!(title: "Apprendre le piano")
      objective.poser_etapes!(etapes)
      assert_equal ["Q1 ?", "Q2 ?", "Q3 ?"], objective.steps.find_by(position: 1).champs_list
      assert_equal Step::QUESTIONS["lecture"], objective.steps.find_by(position: 2).champs_list
    end
  end

  test "le catalogue donne un chat neuf à chaque défi : jamais les questions d'un défi dans un autre" do
    entrees = {
      "apprendre le piano" => { "titre" => "Apprendre le piano", "categorie" => "apprendre", "etapes" => [ETAPES[0]] .map(&:dup) },
      "courir" => { "titre" => "Courir", "categorie" => "bouger", "etapes" => [{ "numero" => 1, "type" => "action", "intitule" => "Marcher dix minutes" }] }
    }
    chats = []
    factory = -> { FakeChat.new({ "1" => ["Question un du défi ?", "Question deux du défi ?", "Question trois du défi ?"] }.to_json).tap { |c| chats << c } }
    CatalogueDecoupe.avec(entrees) do
      CatalogueDecoupe.stub_save { CatalogueDecoupe.questionner!(concurrency: 2, force: true, chat_factory: factory) }
    end
    assert_equal 2, chats.size
    assert chats.all? { |c| c.asked.size == 1 }, "un seul message par chat"
  end
end
