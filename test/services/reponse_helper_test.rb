require "test_helper"

# Aide à la réponse (US24) : jamais « faux », toujours une sortie
class ReponseHelperTest < ActiveSupport::TestCase
  FakeChat = ObjectiveSplitterTest::FakeChat

  setup do
    user = User.create!(anonymous_token: SecureRandom.uuid)
    objective = user.objectives.create!(title: "Changer de métier")
    @step = objective.steps.create!(position: 2, title: "Lister trois compétences que vous aimez utiliser", kind: "reponse",
                                    champs: ["Compétence 1", "Compétence 2", "Compétence 3"], duration_min: 10)
  end

  test "une réponse suffisante est acceptée" do
    chat = FakeChat.new({ suffisante: true, aide: "" }.to_json)
    result = ReponseHelper.new(@step, ["écouter", "organiser", "expliquer"], chat: chat).call

    assert result.sufficient
    assert_match "Compétence 1 : écouter", chat.asked.first
    assert_match "Consigne de l'étape : Lister trois compétences", chat.asked.first
  end

  test "une étape à faire : le compte rendu est relu avec sa propre consigne (29 octobre)" do
    action = @step.objective.steps.create!(position: 3, title: "Courir 10 minutes sans s'arrêter", kind: "action", duration_min: 10)
    chat = FakeChat.new({ suffisante: true, aide: "" }.to_json)
    result = ReponseHelper.new(action, ["J'ai couru 10 minutes au parc"], chat: chat).call

    assert result.sufficient
    assert_match "Étape à faire : Courir 10 minutes", chat.asked.first
    assert_match "Ce que j'ai fait : J'ai couru 10 minutes au parc", chat.asked.first
    assert_no_match "Consigne de l'étape", chat.asked.first
  end

  test "une aide est renvoyée telle quelle, sans point d'exclamation" do
    chat = FakeChat.new({ suffisante: false, aide: "Pouvez-vous citer une compétence que vos collègues vous reconnaissent ! Par exemple expliquer simplement." }.to_json)
    result = ReponseHelper.new(@step, ["", "", ""], chat: chat).call

    assert_not result.sufficient
    assert_equal "Pouvez-vous citer une compétence que vos collègues vous reconnaissent  Par exemple expliquer simplement.".squish, result.help
  end

  test "un mot interdit ou une aide vide donnent le texte de repli, et une panne une sortie" do
    chat = FakeChat.new({ suffisante: false, aide: "C'est faux, recommencez." }.to_json)
    assert_equal ReponseHelper::FALLBACK_HELP, ReponseHelper.new(@step, ["a"], chat: chat).call.help

    chat = FakeChat.new({ suffisante: false, aide: "" }.to_json)
    assert_equal ReponseHelper::FALLBACK_HELP, ReponseHelper.new(@step, ["a"], chat: chat).call.help

    result = ReponseHelper.new(@step, ["a"], chat: FakeChat.new("pas du json")).call
    assert_not result.sufficient
    assert_equal ReponseHelper::UNAVAILABLE_HELP, result.help
  end
end
