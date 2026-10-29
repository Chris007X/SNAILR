require "test_helper"

class ObjectiveSplitterTest < ActiveSupport::TestCase
  # Faux chat RubyLLM : renvoie les réponses dans l'ordre et garde les questions posées.
  class FakeChat
    Reply = Struct.new(:content)
    attr_reader :asked

    def initialize(*replies)
      @replies = replies
      @asked = []
    end

    def with_instructions(_) = self

    def ask(prompt)
      @asked << prompt
      Reply.new(@replies.shift)
    end
  end

  # Faux chat en flux : livre la réponse par morceaux au bloc, puis la renvoie entière
  class FakeStreamingChat < FakeChat
    def ask(prompt)
      @asked << prompt
      full = @replies.shift
      full.scan(/.{1,17}/m).each { |piece| yield Reply.new(piece) } if block_given?
      Reply.new(full)
    end
  end

  VALID = {
    etapes: [
      { numero: 1, type: "action", intitule: "Placer la main droite sur do-ré-mi et les jouer dix fois", duree_min: 15 },
      { numero: 2, type: "lecture", intitule: "Lire trois minutes sur la clé de sol", duree_min: 5 },
      { numero: 3, type: "action", intitule: "Jouer la gamme de do à deux mains", duree_min: 20 },
      { numero: 4, type: "quiz", intitule: "Répondre à trois questions sur les notes", duree_min: 2 },
      { numero: 5, type: "defi", intitule: "Jouer une mélodie simple en dix minutes", duree_min: 10 }
    ]
  }.to_json

  def with_step_one(changes)
    data = JSON.parse(VALID)
    data["etapes"][0].merge!(changes)
    data.to_json
  end

  test "une réponse valide donne 5 étapes au premier essai" do
    result = ObjectiveSplitter.new("Apprendre le piano", chat: FakeChat.new(VALID)).call

    assert result.success?
    assert_equal 1, result.attempts
    assert_equal 5, result.steps.size
    assert_equal({ position: 1, title: "Placer la main droite sur do-ré-mi et les jouer dix fois", duration_min: 15, kind: "action", champs: nil }, result.steps.first)
  end

  test "les barrières markdown et un tableau nu sont acceptés" do
    fenced = "```json\n#{JSON.parse(VALID)["etapes"].to_json}\n```"
    result = ObjectiveSplitter.new("Apprendre le piano", chat: FakeChat.new(fenced)).call

    assert result.success?
  end

  test "une étape 1 de plus de 30 minutes déclenche un second essai" do
    chat = FakeChat.new(with_step_one("duree_min" => 45), VALID)
    result = ObjectiveSplitter.new("Apprendre le piano", chat: chat).call

    assert result.success?
    assert_equal 2, result.attempts
    assert_equal ObjectiveSplitter::RETRY_PROMPT, chat.asked.last
  end

  test "deux réponses fausses donnent une erreur" do
    chat = FakeChat.new("pas du json", with_step_one("type" => "pause"))
    result = ObjectiveSplitter.new("Apprendre le piano", chat: chat).call

    assert_not result.success?
    assert_equal 2, result.attempts
    assert_match "étape 1 de type pause", result.error
  end

  test "une étape de type réponse porte un à trois champs et une consigne sans papier (US24)" do
    data = JSON.parse(VALID)
    data["etapes"][1] = { "numero" => 2, "type" => "reponse", "intitule" => "Lister trois compétences que vous aimez utiliser", "duree_min" => 10,
                          "champs" => ["Compétence 1", "Compétence 2", "Compétence 3"] }
    result = ObjectiveSplitter.new("Changer de métier", chat: FakeChat.new(data.to_json)).call
    assert result.success?, result.error
    assert_equal ["Compétence 1", "Compétence 2", "Compétence 3"], result.steps[1][:champs]
    assert_nil result.steps[0][:champs]

    bad = data.deep_dup
    bad["etapes"][1]["champs"] = []
    assert_not ObjectiveSplitter.new("Changer de métier", chat: FakeChat.new(bad.to_json, bad.to_json)).call.success?

    bad = data.deep_dup
    bad["etapes"][1]["intitule"] = "Écrire sur une feuille de papier trois compétences"
    assert_not ObjectiveSplitter.new("Changer de métier", chat: FakeChat.new(bad.to_json, bad.to_json)).call.success?
  end

  test "les contrôles de format sont appliqués" do
    bad = {
      "4 étapes" => { etapes: JSON.parse(VALID)["etapes"].first(4) }.to_json,
      "sans verbe à l'infinitif" => with_step_one("intitule" => "La main droite sur le clavier"),
      "intitulé trop court" => with_step_one("intitule" => "Jouer"),
      "type inconnu" => with_step_one("type" => "sport"),
      "deux types de suite" => with_step_one("type" => "lecture")
    }

    bad.each do |label, reply|
      result = ObjectiveSplitter.new("Apprendre le piano", chat: FakeChat.new(reply, reply)).call
      assert_not result.success?, "#{label} aurait dû être refusé"
    end
  end

  test "l'étape 1 est annoncée dès que son intitulé est lisible dans le flux, avant la fin (29 octobre)" do
    annonces = []
    splitter = ObjectiveSplitter.new("Apprendre le piano", chat: FakeStreamingChat.new(VALID))
    splitter.on_first_step = ->(title) { annonces << title }
    result = splitter.call

    assert result.success?
    assert_equal ["Placer la main droite sur do-ré-mi et les jouer dix fois"], annonces, "une seule annonce, la première étape"
    assert_equal 5, result.steps.size
  end

  test "sans écouteur, pas de flux ; les règles de forme se vérifient aussi de l'extérieur" do
    result = ObjectiveSplitter.new("Apprendre le piano", chat: FakeChat.new(VALID)).call
    assert result.success?
    assert_nil ObjectiveSplitter.valider(result.steps)
    assert_match(/étapes au lieu de 5/, ObjectiveSplitter.valider(result.steps.first(4)))
  end

  # Les trois questions de « C'est fait » (29 octobre) : gardées quand elles sont bien formées, sinon celles du type
  test "les questions d'une étape entrent dans ses champs, les mal formées sont écartées sans faire échouer le découpage" do
    etapes = [
      { numero: 1, type: "action", intitule: "Télécharger une application de piano", duree_min: 10,
        questions: ["Quelle application avez-vous installée ?", "Combien de temps l'avez-vous parcourue ?", "Qu'en pensez-vous ?"] },
      { numero: 2, type: "reponse", intitule: "Lister trois raisons de vouloir apprendre", duree_min: 10, champs: ["Raison 1", "Raison 2"] },
      { numero: 3, type: "lecture", intitule: "Lire une fiche sur les notes du clavier", duree_min: 15, questions: ["Trop court", "Deux seulement"] },
      { numero: 4, type: "defi", intitule: "Placer les sept notes sur le clavier", duree_min: 15 },
      { numero: 5, type: "reponse", intitule: "Nommer deux morceaux à jouer en premier", duree_min: 10, champs: ["Morceau 1", "Morceau 2"] }
    ]
    result = ObjectiveSplitter.new("Apprendre le piano", chat: FakeChat.new({ etapes: etapes }.to_json)).call

    assert result.success?, result.error
    assert_equal ["Quelle application avez-vous installée ?", "Combien de temps l'avez-vous parcourue ?", "Qu'en pensez-vous ?"], result.steps[0][:champs]
    assert_equal ["Raison 1", "Raison 2"], result.steps[1][:champs]
    assert_nil result.steps[2][:champs], "deux questions au lieu de trois : celles du type serviront"
    assert_nil result.steps[3][:champs]
  end
end
