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

  test "une réponse suffisante est acceptée, avec le mot et la piste du modèle" do
    chat = FakeChat.new({ suffisante: true, mot: "Écouter, organiser, expliquer : trois verbes bien à vous.", piste: "Laquelle utilisez-vous le plus souvent ?" }.to_json)
    result = ReponseHelper.new(@step, ["écouter", "organiser", "expliquer"], chat: chat).call

    assert result.sufficient
    assert_not result.unavailable?
    assert_equal "Écouter, organiser, expliquer : trois verbes bien à vous.", result.mot
    assert_equal "Laquelle utilisez-vous le plus souvent ?", result.piste
    assert_match "Compétence 1 : écouter", chat.asked.first
    assert_match "Consigne de l'étape : Lister trois compétences", chat.asked.first
  end

  test "le mot et la piste ne portent jamais d'adresse web, de mot interdit ni de point d'exclamation" do
    chat = FakeChat.new({ suffisante: true, mot: "Bravo !", piste: "Lisez ceci : https://exemple.fr/article" }.to_json)
    result = ReponseHelper.new(@step, ["a", "b", "c"], chat: chat).call
    assert result.sufficient
    assert_equal "Bravo", result.mot
    assert_equal "", result.piste, "une piste avec une adresse est écartée"

    chat = FakeChat.new({ suffisante: true, mot: "C'est faux mais passons", piste: "Allez sur monsite.com" }.to_json)
    result = ReponseHelper.new(@step, ["a", "b", "c"], chat: chat).call
    assert_equal "", result.mot
    assert_equal "", result.piste
  end

  test "une étape à faire : le compte rendu est relu avec sa propre consigne (29 octobre)" do
    action = @step.objective.steps.create!(position: 3, title: "Courir 10 minutes sans s'arrêter", kind: "action", duration_min: 10)
    chat = FakeChat.new({ suffisante: true, aide: "" }.to_json)
    result = ReponseHelper.new(action, ["J'ai couru 10 minutes au parc"], chat: chat).call

    assert result.sufficient
    assert_match "Étape à faire : Courir 10 minutes", chat.asked.first
    assert_match "Qu'avez-vous fait, concrètement ? : J'ai couru 10 minutes au parc", chat.asked.first, "les questions de son type servent de libellés"
    assert_no_match "Consigne de l'étape", chat.asked.first

    # Un lien donné : son titre, sa description et sa durée sont dits au modèle, jamais plus
    lecture = LienLecteur::Lecture.new(url: "https://vimeo.com/1", titre: "Ma sortie", description: "Au parc", duree_s: 605, lue: true)
    chat = FakeChat.new({ suffisante: true, mot: "", piste: "" }.to_json)
    ReponseHelper.new(action, ["Voir la vidéo"], lien: lecture, chat: chat).call
    assert_match "Lien donné : https://vimeo.com/1 · Page : « Ma sortie » · Description : Au parc · Durée : 10 min 05", chat.asked.first

    illisible = LienLecteur::Lecture.new(url: "https://exemple.fr/x", lue: false)
    chat = FakeChat.new({ suffisante: false, aide: "Que retenez-vous de cette page ?" }.to_json)
    ReponseHelper.new(action, [""], lien: illisible, chat: chat).call
    assert_match "Lien donné : https://exemple.fr/x (page illisible pour l'app)", chat.asked.first
  end

  test "un compte rendu sans contenu reçoit le repli dédié : un détail concret" do
    action = @step.objective.steps.create!(position: 3, title: "Courir 10 minutes sans s'arrêter", kind: "action", duration_min: 10)
    chat = FakeChat.new({ suffisante: false, aide: "" }.to_json)
    assert_equal ReponseHelper::FALLBACK_DETAIL, ReponseHelper.new(action, ["fait"], chat: chat).call.help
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
    assert result.unavailable?
    assert_equal ReponseHelper::UNAVAILABLE_HELP, result.help
  end
end
