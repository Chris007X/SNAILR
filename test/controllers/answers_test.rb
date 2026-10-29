require "test_helper"
require_relative "../services/objective_splitter_test"

# Répondre à une étape dans sa fenêtre (US24)
class AnswersTest < ActionDispatch::IntegrationTest
  FakeChat = ObjectiveSplitterTest::FakeChat
  class FakeHelper
    class << self
      attr_accessor :results, :real

      # Le pré-filtre sans modèle reste celui du vrai service
      def triviale?(...) = real.triviale?(...)
      def sans_contenu(...) = real.sans_contenu(...)
    end

    def initialize(_step, _contenus, lien: nil, chat: nil) = nil
    def call = self.class.results.shift
  end

  setup do
    get root_path
    @objective = User.last.objectives.create!(title: "Changer de métier", status: :in_progress)
    @objective.make_principal!
    @first = @objective.steps.create!(position: 1, title: "Lire une fiche métier", kind: "lecture", duration_min: 5)
    @step = @objective.steps.create!(position: 2, title: "Lister trois compétences que vous aimez utiliser", kind: "reponse",
                                     champs: ["Compétence 1", "Compétence 2", "Compétence 3"], duration_min: 10)
    @objective.steps.create!(position: 3, title: "Choisir une compétence à montrer", kind: "action", duration_min: 15)
    @first.complete!
    @helper_was = ReponseHelper
  end

  def with_fake_helper(*results)
    FakeHelper.results = results
    FakeHelper.real = @helper_was
    Object.send(:remove_const, :ReponseHelper)
    Object.const_set(:ReponseHelper, FakeHelper)
    yield
  ensure
    Object.send(:remove_const, :ReponseHelper)
    Object.const_set(:ReponseHelper, @helper_was)
  end

  def send_answer(contenus)
    post reponse_step_path(@step), params: { contenus: contenus }, headers: { "Accept" => "application/json" }
    response.parsed_body
  end

  test "la carte propose « Répondre », la fenêtre a un champ par libellé, et Compte mentionne le fournisseur" do
    get objective_path(@objective)
    assert_select ".step-modal[data-step-id=?] .answer-form", @step.id.to_s, 1, "le formulaire de réponse est dans la fenêtre de l'étape"
    assert_select ".btn-complete[hidden]", text: "Passer à la suite"
    assert_select "#stepModal-#{@step.id} .answer-form textarea[name='contenus[]'][maxlength=500]", 3
    assert_select "#stepModal-#{@step.id} .answer-form label span", "Compétence 2"
    assert_select "#stepModal-#{@step.id} button[type=submit]", "Envoyer ma réponse"
    assert_select "#stepModal-#{@step.id} .answer-skip[hidden]", "Passer à la suite"

    get compte_path
    assert_select ".card-text", /envoyés au fournisseur du modèle de langage/
  end

  test "chaque étape se finit par son compte rendu, relu par l'app, avec un mot et une piste (29 octobre)" do
    @step.complete!
    third = @objective.steps.find_by(position: 3)

    get objective_path(@objective)
    # « C'est fait » ouvre les trois questions de l'étape (celles de son type, faute de questions propres)
    assert_select ".btn-done:not([hidden])", "C'est fait"
    assert_select "#stepModal-#{third.id} .answer-form--note[hidden]", 1, "les questions attendent « C'est fait »"
    assert_select "#stepModal-#{third.id} .answer-kicker", "Racontez en trois réponses, courtes."
    assert_equal Step::QUESTIONS["action"], css_select("#stepModal-#{third.id} .answer-form > label > span").map(&:text)
    assert_select "#stepModal-#{third.id} textarea[name='contenus[]']", 3
    assert_select "#stepModal-#{third.id} details.answer-link:not([open]) input[type=url][name=lien]", 1, "le lien est là, replié : l'étape ne parle pas de lire"
    assert_select "#stepModal-#{third.id} button[type=submit]", "Envoyer et valider"
    assert_select ".btn-complete[hidden]", text: "Passer à la suite"
    assert_select ".btn-already", 0
    # L'étape 1, passée sans compte rendu : ses questions restent ouvertes, pour la raconter après coup
    assert_select "#stepModal-#{@first.id} .answer-form--apres-coup:not([hidden]) .answer-kicker", /n'a pas été racontée/
    assert_equal Step::QUESTIONS["lecture"], css_select("#stepModal-#{@first.id} .answer-form > label > span").map(&:text)
    assert_select "#stepModal-#{@first.id} .answer-form--apres-coup button[type=submit]", "Envoyer"
    assert_select "#stepModal-#{@first.id} .answer-skip", 0

    with_fake_helper(ReponseHelper::Result.new(sufficient: true, help: "", mot: "Montrer une compétence à un collègue, c'est déjà un premier public.", piste: "Et si vous notiez sa première question ?")) do
      post reponse_step_path(third), params: { contenus: ["J'ai montré ma compétence à un collègue"] }, headers: { "Accept" => "application/json" }
      assert_response :success
      body = response.parsed_body
      assert body["accepted"]
      assert_not body["apres_coup"]
      assert_equal "Montrer une compétence à un collègue, c'est déjà un premier public.", body["mot"]
      assert_equal "Et si vous notiez sa première question ?", body["piste"]
      assert third.reload.done
      assert third.prouvee?
      reponse = third.reponse_acceptee
      assert_equal "J'ai montré ma compétence à un collègue", reponse.contenus.first
      assert_equal body["mot"], reponse.mot
      assert reponse.relue
    end

    get objective_path(@objective)
    assert_select "#stepModal-#{third.id} .answer-form[data-done] textarea[readonly]", text: "J'ai montré ma compétence à un collègue"
    assert_select "#stepModal-#{third.id} .answer-mot", /premier public/
    assert_select "#stepModal-#{third.id} .answer-piste", /Une piste : Et si vous notiez/

    # Une étape qui parle de lire ou de filmer ouvre le lien d'elle-même ; une étape à venir garde son champ caché
    autre = User.last.objectives.create!(title: "Parler en public", status: :in_progress)
    lire = autre.steps.create!(position: 1, title: "Lire un article sur les techniques de présentation orale", kind: "lecture", duration_min: 15)
    filmer = autre.steps.create!(position: 2, title: "Filmer une démonstration de deux minutes sans interruption", kind: "action", duration_min: 20)
    get objective_path(autre)
    assert_select "#stepModal-#{lire.id} .answer-form--note[hidden] details.answer-link[open]", 1
    assert_select "#stepModal-#{filmer.id} .answer-form--note[hidden] details.answer-link[open]", 1
    assert_select ".btn-start:not([hidden])", "Je commence"
    assert_select ".btn-done:not([hidden])", "C'est fait"
    assert_select ".btn-complete[hidden]", text: "Passer à la suite"

    # Une étape dont le découpage a écrit les questions les pose telles quelles ; après une aide, elles restent ouvertes
    lire.update!(champs: ["Quel article avez-vous lu ?", "Combien de temps ?", "Qu'en retenez-vous ?"])
    lire.reponses.create!(contenus: ["un article"], verdict: "aidee", aide: "Lequel ?")
    get objective_path(autre)
    assert_equal ["Quel article avez-vous lu ?", "Combien de temps ?", "Qu'en retenez-vous ?"], css_select("#stepModal-#{lire.id} .answer-form > label > span").map(&:text)
    assert_select "#stepModal-#{lire.id} .answer-form--note:not([hidden])", 1
    assert_select ".btn-done[hidden]", 1
  end

  test "des réponses sans contenu sont renvoyées sans appel au modèle, et rien du tout n'est refusé en clair (29 octobre)" do
    with_fake_helper(ReponseHelper::Result.new(sufficient: true, help: "")) do
      body = send_answer(["ok", "", "fait"])
      assert_response :success
      assert_not body["accepted"]
      assert_equal @helper_was::FALLBACK_HELP, body["aide"]
      assert_equal 1, FakeHelper.results.size, "le modèle n'a pas été appelé"
      assert_equal 1, @step.reponses.count

      body = send_answer(["", "", ""])
      assert_response :unprocessable_entity
      assert_equal "Une réponse, même courte, et je regarde.", body["error"]
    end
  end

  test "le lien donné est lu (titre, durée) et gardé ; un modèle indisponible garde le compte rendu et fait l'étape (29 octobre)" do
    lecteur = ->(uri) {
      assert_equal "vimeo.com", uri.host
      LienLecteur::Page.new(code: 200, content_type: "application/json", body: { title: "Ma démo", duration: 127 }.to_json)
    }
    with_fake_helper(ReponseHelper::Result.new(sufficient: true, help: "", mot: "Deux minutes sept, d'une traite.", piste: "")) do
      LienLecteur.avec(lecteur) do
        post reponse_step_path(@step), params: { contenus: ["écouter", "organiser", "expliquer"], lien: "https://vimeo.com/12345" }, headers: { "Accept" => "application/json" }
      end
    end
    assert_response :success
    assert_equal "Ma démo", response.parsed_body["lien_titre"]
    reponse = @step.reload.reponse_acceptee
    assert_equal "https://vimeo.com/12345", reponse.lien
    assert_equal "Ma démo", reponse.lien_titre
    assert_equal 127, reponse.lien_duree
    assert_equal "2 min 07", reponse.lien_duree_label
    assert Event.find_by(name: "reponse_envoyee").properties["lien"]

    get objective_path(@objective)
    assert_select "#stepModal-#{@step.id} .answer-lien a[href=?]", "https://vimeo.com/12345", text: "Ma démo"
    assert_select "#stepModal-#{@step.id} .answer-lien", /Ma démo · 2 min 07/

    # Une adresse qui n'en est pas une est refusée avant tout appel
    third = @objective.steps.find_by(position: 3)
    post reponse_step_path(third), params: { contenus: ["fait"], lien: "javascript:alert(1)" }, headers: { "Accept" => "application/json" }
    assert_response :unprocessable_entity
    assert_match(/http/, response.parsed_body["error"])

    # Le modèle ne répond pas : la personne n'en est pas comptable, le compte rendu est gardé sans relecture, l'étape est faite
    with_fake_helper(ReponseHelper::Result.new(sufficient: false, help: ReponseHelper::UNAVAILABLE_HELP, unavailable: true)) do
      post reponse_step_path(third), params: { contenus: ["Une compétence montrée à Léa, dix minutes"] }, headers: { "Accept" => "application/json" }
    end
    assert_response :success
    assert response.parsed_body["accepted"]
    assert_equal ReponseHelper::UNAVAILABLE_HELP, response.parsed_body["note"]
    assert third.reload.done
    assert_not third.reponse_acceptee.relue
  end

  test "une étape passée sans compte rendu peut le recevoir après coup : la spirale ne bouge pas, le défi devient prouvé (29 octobre)" do
    assert_not @first.prouvee?
    with_fake_helper(ReponseHelper::Result.new(sufficient: true, help: "", mot: "Une fiche métier lue en entier.", piste: "")) do
      post reponse_step_path(@first), params: { contenus: ["La fiche métier de développeuse, lue en entier"] }, headers: { "Accept" => "application/json" }
    end
    assert_response :success
    body = response.parsed_body
    assert body["accepted"]
    assert body["apres_coup"]
    assert_nil body["next_step_id"], "rien ne bouge sur la spirale"
    assert @first.reload.prouvee?
    assert_equal @step, @objective.reload.current_step, "l'étape en cours reste la même"
    assert Event.find_by(name: "reponse_acceptee").properties["apres_coup"]

    # Une étape déjà racontée n'accepte plus rien, une étape à venir non plus
    post reponse_step_path(@first), params: { contenus: ["encore"] }, headers: { "Accept" => "application/json" }
    assert_response :unprocessable_entity
    post reponse_step_path(@objective.steps.find_by(position: 3)), params: { contenus: ["trop tôt"] }, headers: { "Accept" => "application/json" }
    assert_response :unprocessable_entity
  end

  test "une réponse suffisante fait l'étape ; sinon une aide, puis « Passer à la suite » après deux aides, trois envois au plus" do
    with_fake_helper(
      ReponseHelper::Result.new(sufficient: false, help: "Pouvez-vous préciser la troisième ?"),
      ReponseHelper::Result.new(sufficient: false, help: "Un exemple : expliquer simplement."),
      ReponseHelper::Result.new(sufficient: true, help: "")
    ) do
      body = send_answer(["écouter", "organiser", ""])
      assert_response :success
      assert_not body["accepted"]
      assert_equal "Pouvez-vous préciser la troisième ?", body["aide"]
      assert_equal 1, body["aides"]
      assert_not body["skip"]
      assert_equal "écouter", @step.reponses.last.contenus[0], "le texte de la personne est gardé"

      body = send_answer(["écouter", "organiser", "expliquer"])
      assert_equal 2, body["aides"]
      assert body["skip"], "après deux aides, passer à la suite est proposé"
      assert_not @step.reload.done

      body = send_answer(["écouter", "organiser", "expliquer simplement"])
      assert body["accepted"]
      assert @step.reload.done
      assert_equal 3, body["next_step_id"] && @objective.current_step.position
      assert_equal 1, @step.reponses.acceptees.count
      assert_equal %w[reponse_envoyee reponse_aidee reponse_envoyee reponse_aidee reponse_envoyee reponse_acceptee etape_validee],
                   Event.where(name: %w[reponse_envoyee reponse_aidee reponse_acceptee etape_validee]).order(:created_at, :id).pluck(:name)
    end

    get objective_path(@objective)
    assert_select "#stepModal-#{@step.id} .answer-form[data-done] textarea[readonly]", 3
    assert_select "#stepModal-#{@step.id} .answer-form textarea", text: "expliquer simplement"
  end

  test "au-delà de trois envois, plus d'appel au LLM, seulement passer à la suite ; et pas de réponse sur une autre étape" do
    3.times { @step.reponses.create!(contenus: ["a"], verdict: "aidee", aide: "Précisez") }

    with_fake_helper do
      body = send_answer(["b"])
      assert_response :unprocessable_entity
      assert body["skip"]
    end

    post reponse_step_path(@objective.steps.find_by(position: 3)), params: { contenus: ["x"] }, headers: { "Accept" => "application/json" }
    assert_response :unprocessable_entity, "une étape à venir n'attend rien"

    patch mark_step_as_done_step_path(@step), headers: { "Accept" => "application/json" }
    assert_response :success
    assert @step.reload.done, "« Passer à la suite » est un « C'est fait »"
  end

  test "la fiche de l'app : proposée sur une lecture, écrite à la demande, refusée en clair quand l'app ne peut pas (29 octobre)" do
    @step.complete!
    third = @objective.steps.find_by(position: 3)
    lecture = @objective.steps.create!(position: 4, title: "Lire une fiche de vocabulaire contenant les vingt phrases clés", kind: "lecture", duration_min: 20)

    get objective_path(@objective)
    assert_select "#stepModal-#{lecture.id} .btn-fiche", "Voir la fiche de l'app"
    assert_select "#stepModal-#{lecture.id} .step-fiche-card[hidden] .step-fiche-kicker", /Écrite par l'app/
    assert_select "#stepModal-#{third.id} .btn-fiche", 0, "une action n'a pas de fiche"

    FicheRedacteur.avec(FakeChat.new("Una mesa para dos — Une table pour deux\nLa cuenta — L'addition")) do
      post fiche_step_path(lecture), headers: { "Accept" => "application/json" }
    end
    assert_response :success
    assert_equal "Una mesa para dos — Une table pour deux\nLa cuenta — L'addition", response.parsed_body["fiche"]
    assert Event.find_by(name: "fiche_vue").properties["ecrite"]

    post fiche_step_path(lecture), headers: { "Accept" => "application/json" }
    assert_response :unprocessable_entity
    assert_equal FicheRedacteur::REFUS, response.parsed_body["error"], "sans modèle : l'app dit qu'elle ne peut pas"

    post fiche_step_path(third), headers: { "Accept" => "application/json" }
    assert_response :unprocessable_entity

    # Des applications à installer : la fiche le dit, pour que l'écran ajoute un lien de recherche par ligne
    appli = @objective.steps.create!(position: 5, title: "Télécharger une application gratuite d'apprentissage de l'espagnol", kind: "action", duration_min: 10)
    FicheRedacteur.avec(FakeChat.new("Duolingo — gratuite, leçons de cinq minutes\nBabbel — abonnement, cours structurés")) do
      post fiche_step_path(appli), headers: { "Accept" => "application/json" }
    end
    assert_response :success
    assert response.parsed_body["recherche"]
  end

  test "tutos et ressources : proposés sur une étape à faire, jamais sur une réponse à écrire (29 octobre)" do
    third = @objective.steps.find_by(position: 3)
    get objective_path(@objective)
    assert_select "#stepModal-#{third.id} .btn-ressources", "Tutos et ressources"
    assert_select "#stepModal-#{third.id} .step-ressources-list[hidden]", 1
    assert_select "#stepModal-#{@step.id} .btn-ressources", 0, "une étape réponse n'en a pas"

    post ressources_step_path(third), headers: { "Accept" => "application/json" }
    assert_response :success
    ressources = response.parsed_body["ressources"]
    assert_equal 3, ressources.size, "sans modèle dans les tests : trois recherches (vidéos, articles, images)"
    assert ressources.all? { |r| r["recherche"] && r["url"].start_with?("https://") }
    assert_equal 0, Event.find_by(name: "ressources_vues").properties["trouvees"]

    post ressources_step_path(@step), headers: { "Accept" => "application/json" }
    assert_response :unprocessable_entity
  end
end
