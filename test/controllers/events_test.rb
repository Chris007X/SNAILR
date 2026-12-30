require "test_helper"

# Plan de marquage (US06) : les cinq événements du cœur.
class EventsTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  test "la première requête ouvre une session, pas la suivante" do
    get root_path
    assert_equal 1, Event.where(name: "session_ouverte").count
    event = Event.last
    assert_equal "B", event.properties["variante"], "majeur par défaut depuis le 30 déc. 2026 : version avec points"
    assert event.properties["session_id"].present?

    get root_path
    assert_equal 1, Event.where(name: "session_ouverte").count
  end

  test "la fermeture envoyée par le navigateur garde la dernière durée de la session" do
    get root_path
    session_id = Event.last.properties["session_id"]

    post events_path, params: { name: "session_fermee", session_id: session_id, properties: { duree_s: 12 } }
    assert_response :no_content
    post events_path, params: { name: "session_fermee", session_id: session_id, properties: { duree_s: 40 } }

    closes = Event.where(name: "session_fermee")
    assert_equal 1, closes.count
    assert_equal 40, closes.first.properties["duree_s"]
  end

  test "le navigateur ne peut pas enregistrer n'importe quel événement" do
    get root_path
    post events_path, params: { name: "etape_validee" }

    assert_response :unprocessable_entity
    assert_equal 0, Event.where(name: "etape_validee").count
  end

  test "créer un défi et valider une étape sont enregistrés" do
    get root_path
    post objectives_path, params: { objective: { title: "Apprendre le piano" } }
    objective = Objective.last

    created = Event.find_by(name: "objectif_cree")
    assert_equal objective.id, created.properties["objectif_id"]
    assert_equal 18, created.properties["longueur"]

    step = objective.steps.create!(position: 1, title: "Jouer la gamme de do")
    objective.update!(status: :in_progress)
    patch mark_step_as_done_step_path(step), headers: { "Accept" => "application/json" }

    validated = Event.find_by(name: "etape_validee")
    assert_equal 1, validated.properties["numero"]
    assert_equal objective.id, validated.properties["objectif_id"]
  end

  test "le découpage reçu est enregistré avec son délai et ses essais" do
    user = User.create!(anonymous_token: SecureRandom.uuid)
    objective = user.objectives.create!(title: "Apprendre le piano")
    steps = (1..5).map { |n| { position: n, title: "Jouer la gamme numéro #{n}", duration_min: 10, kind: n.odd? ? "action" : "lecture" } }
    LlmResponseJobTest::FakeSplitter.result = ObjectiveSplitter::Result.new(steps: steps, attempts: 2, raw: "[]")
    LlmResponseJob.splitter_class = LlmResponseJobTest::FakeSplitter

    LlmResponseJob.perform_now(objective.id)

    event = Event.find_by(name: "decoupage_recu")
    assert_equal 2, event.properties["essais"]
    assert_equal true, event.properties["succes"]
    assert_equal 10, event.properties["duree_etape1_min"]
    assert event.properties["delai_ms"] >= 0
  ensure
    LlmResponseJob.splitter_class = ObjectiveSplitter
  end
end
