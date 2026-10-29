require "test_helper"

# Répondre à une étape dans sa fenêtre (US24)
class AnswersTest < ActionDispatch::IntegrationTest
  class FakeHelper
    class << self
      attr_accessor :results
    end

    def initialize(_step, _contenus, chat: nil) = nil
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

    get realisations_path
    assert_select ".realisation-reponse li", "Compétence 3 : expliquer simplement"
  end

  test "au-delà de trois envois, plus d'appel au LLM, seulement passer à la suite ; et pas de réponse sur une autre étape" do
    3.times { @step.reponses.create!(contenus: ["a"], verdict: "aidee", aide: "Précisez") }

    with_fake_helper do
      body = send_answer(["b"])
      assert_response :unprocessable_entity
      assert body["skip"]
    end

    post reponse_step_path(@first), params: { contenus: ["x"] }, headers: { "Accept" => "application/json" }
    assert_response :unprocessable_entity

    patch mark_step_as_done_step_path(@step), headers: { "Accept" => "application/json" }
    assert_response :success
    assert @step.reload.done, "« Passer à la suite » est un « C'est fait »"
  end
end
