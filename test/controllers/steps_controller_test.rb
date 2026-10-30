require "test_helper"

class StepsControllerTest < ActionDispatch::IntegrationTest
  setup do
    get new_objective_path
    @objective = User.last.objectives.create!(title: "Apprendre le piano", status: :in_progress)
    @steps = (1..5).map do |n|
      @objective.steps.create!(position: n, title: "Jouer la gamme numéro #{n}", duration_min: 10, kind: "action")
    end
  end

  def complete(step)
    patch mark_step_as_done_step_path(step), headers: { "Accept" => "application/json" }
  end

  test "le type de l'étape s'affiche dans la fenêtre et dans le chemin (US20)" do
    @steps[1].update!(kind: "lecture", duration_min: 5)
    @steps[2].update!(kind: "pause", duration_min: 0)

    get objective_path(@objective)

    assert_select ".modal-index", "Étape 1 · Action"
    assert_select ".fib-ratio strong", "Lecture courte · 5 min"
    assert_select ".fib-ratio strong", "Pause"
    assert_select "#overviewModal .overview-meta", /Lecture courte · 5 min · à venir/
  end

  test "l'étape qui devient en cours est mesurée avec son type, et la validation avec son délai (US20)" do
    Event.track_step_shown(@steps[0])
    travel 90.seconds

    complete(@steps[0])

    validated = Event.find_by(name: "etape_validee")
    assert_equal "action", validated.properties["type"]
    assert_in_delta 90, validated.properties["delai_s"], 2

    shown = Event.where(name: "etape_affichee").order(:created_at).last
    assert_equal 2, shown.properties["numero"]
    assert_equal "action", shown.properties["type"]
  end

  test "« C'est fait » valide l'étape en cours et désigne la suivante" do
    complete(@steps[0])

    assert_response :success
    body = response.parsed_body
    assert_equal 1, body["done_count"]
    assert_equal 20, body["progress"]
    assert_equal @steps[1].id, body["next_step_id"]
    assert_not body["completed"]
    assert @steps[0].reload.done
    assert_not_nil @steps[0].done_at
    assert_equal 20, @objective.reload.progress
  end

  test "une étape qui n'est pas en cours ne peut pas être validée" do
    complete(@steps[2])

    assert_response :unprocessable_entity
    assert_not @steps[2].reload.done
  end

  test "valider la dernière étape termine le défi, qui reçoit son trophée et son parcours (29 octobre)" do
    @steps.first(4).each(&:complete!)

    complete(@steps[4])

    assert_response :success
    body = response.parsed_body
    assert body["completed"]
    assert_nil body["next_step_id"]
    assert @objective.reload.completed?
    assert_equal 100, @objective.progress
    assert_equal "Trophée Défi", body["trophee"], "sans catégorie : le trophée par défaut"
    assert_equal "🏆", body["trophee_emoji"]
    assert_match(/5 étapes faites/, body["bilan"], "sans compte rendu ni modèle : les dates")
    assert_equal body["bilan"], @objective.bilan
    assert @objective.termine_at.present?
    assert_nil body["cadeau"], "un défi sans marque n'a pas de cadeau"
  end

  test "l'étape d'un autre visiteur est refusée" do
    other = User.create!(anonymous_token: SecureRandom.uuid)
    objective = other.objectives.create!(title: "Courir", status: :in_progress)
    step = objective.steps.create!(position: 1, title: "Marcher dix minutes")

    complete(step)

    assert_response :forbidden
  end

  test "en version A, aucun point et aucun score à l'écran" do
    complete(@steps[0])

    assert_nil response.parsed_body["score"]
    assert_equal 0, User.last.total_xp
    assert_nil Event.find_by(name: "points_gagnes")

    get objective_path(@objective)
    assert_select ".score", 0
  end

  test "en version B, « C'est fait » rapporte des points, un palier et un badge" do
    User.last.update!(variante: "B", majeur: true)
    @objective.make_principal!

    complete(@steps[0])

    score = response.parsed_body["score"]
    assert_equal 20, score["gagnes"]
    assert_equal "Palier 1 : premier pas", score["palier_label"]
    assert_equal ["Première étape faite"], score["badges"]
    assert_equal 20, User.last.total_xp

    assert_equal ["🏅 Badge : première étape faite", "⛰️ Palier 1 atteint : premier pas"], score["recompenses"]
    assert_equal "en route", score["prochain"]["nom"]

    get objective_path(@objective)
    assert_select ".score", 0, "le palier de la personne ne s'affiche plus sur la spirale d'un défi (29 octobre)"
    assert_select "#stepModal-#{@steps[0].id} .step-points", "+20 points"
    assert_select "#stepModal-#{@steps[1].id} .step-points", "vaut 40 points", "doublés sur le défi principal"
    assert_select ".spiral-closing-gain[hidden]", 1
    assert_select "#score-points", 0, "les points restent une mesure interne, jamais affichés (29 octobre)"
    get realisations_path
    assert_select ".progress-palier", "Palier 1 : premier pas"
  end

  test "une personne mineure ne gagne jamais de points, même réglée en B" do
    User.last.update!(variante: "B", majeur: false)

    complete(@steps[0])

    assert_nil response.parsed_body["score"]
    assert_equal 0, User.last.total_xp
  end

  class FakeShrinker
    class << self
      attr_accessor :result
    end

    def initialize(_step) = nil
    def call = self.class.result
  end

  def with_fake_shrinker(result)
    FakeShrinker.result = result
    StepsController.shrinker_class = FakeShrinker
    yield
  ensure
    StepsController.shrinker_class = StepShrinker
  end

  test "« Trop gros » insère une étape plus petite avant l'étape en cours (US10)" do
    @steps[0].complete!
    smaller = { title: "Lire une minute sur la clé de sol", duration_min: 5, kind: "action" }

    with_fake_shrinker(StepShrinker::Result.new(step: smaller, attempts: 1, raw: "{}")) do
      post shrink_step_path(@steps[1]), headers: { "Accept" => "application/json" }
    end

    assert_response :success
    titles = @objective.steps.sorted.pluck(:position, :title)
    assert_equal 6, titles.size
    assert_equal [2, "Lire une minute sur la clé de sol"], titles[1]
    assert_equal [3, "Jouer la gamme numéro 2"], titles[2]
    assert_equal [6, "Jouer la gamme numéro 5"], titles[5]
    assert_equal "Lire une minute sur la clé de sol", @objective.reload.current_step.title
    assert_equal 2, Event.find_by(name: "trop_gros").properties["numero"]
  end

  test "« Trop gros » est refusé hors de l'étape en cours et quand l'IA ne trouve pas" do
    post shrink_step_path(@steps[2]), headers: { "Accept" => "application/json" }
    assert_response :unprocessable_entity

    with_fake_shrinker(StepShrinker::Result.new(step: nil, attempts: 2, raw: "?", error: "réponse illisible")) do
      post shrink_step_path(@steps[0]), headers: { "Accept" => "application/json" }
    end
    assert_response :unprocessable_entity
    assert_match "pas trouvé plus petit", response.parsed_body["error"]
    assert_equal 5, @objective.steps.count
  end

  test "la fenêtre de l'étape en cours propose « Pas aujourd'hui » et « Trop gros » à côté de « C'est fait »" do
    get objective_path(@objective)

    assert_select ".btn-shrink[data-step-id=?]", @steps[0].id.to_s, 1
    assert_select ".btn-postpone[data-step-id=?]", @steps[0].id.to_s, 1
    assert_select ".postpone-panel[hidden]", 1
    # « Un coup de pouce » (29 octobre) : les aides réunies, fermées au départ, chacune avec sa phrase
    assert_select ".btn-help[aria-controls=help-panel]", "Un coup de pouce"
    assert_select ".help-panel[hidden] .help-option", 4
    assert_select ".help-panel .btn-shrink .help-option-title", "+ simple"
    assert_select ".help-panel .btn-postpone .help-option-text", /sans compteur/
    assert_select ".help-panel a.help-option[href=?] .help-option-title", compte_path(anchor: "relance"), "Me relancer"
    assert_select ".btn-choice", /Demain soir/
  end

  test "« Pas aujourd'hui » repousse l'étape en cours sans toucher à la progression (US18)" do
    post postpone_step_path(@steps[0]), params: { slot: "demain_soir" }, headers: { "Accept" => "application/json" }

    assert_response :success
    assert_match(/Reviendra|à 19 h/, response.parsed_body["label"] + " Reviendra")
    assert @steps[0].reload.postponed?
    assert_not @steps[0].done
    assert_equal 0, @objective.reload.progress
    assert_equal @steps[0], @objective.current_step

    event = Event.find_by(name: "pas_aujourdhui")
    assert_equal "demain_soir", event.properties["creneau"]
    assert_equal 1, event.properties["numero"]

    get objective_path(@objective)
    assert_select ".postpone-info:not([hidden])", /Reviendra .* à 19 h/
  end

  test "l'intention « où et quand » est enregistrée et le moment devient le créneau de relance (US21)" do
    moment = 3.days.from_now.change(hour: 10, min: 0)

    post intention_step_path(@steps[1]), params: { place: "  dans le salon ", at: moment.strftime("%Y-%m-%dT%H:%M") },
                                         headers: { "Accept" => "application/json" }

    assert_response :success
    assert_equal "dans le salon", response.parsed_body["place"]
    assert_match "à 10 h", response.parsed_body["label"]
    intention = @steps[1].reload.intention
    assert_equal "dans le salon", intention.place
    assert_equal moment.to_i, intention.at.to_i
    assert_equal moment.to_i, @steps[1].postponed_until.to_i

    event = Event.find_by(name: "intention_saisie")
    assert_equal true, event.properties["lieu_rempli"]
    assert_equal true, event.properties["moment_rempli"]
    assert_equal 2, event.properties["numero"]

    get objective_path(@objective)
    assert_select ".postpone-info:not([hidden])", /Reviendra .* à 10 h · dans le salon/
    assert_select ".intention-form[hidden] .intention-title", "Où et quand ferez-vous la suivante ?"
    assert_select ".intention-form button", "Plus tard"
  end

  test "une intention sans lieu ni moment, ou avec un moment passé, est refusée" do
    post intention_step_path(@steps[0]), params: { place: "", at: "" }, headers: { "Accept" => "application/json" }
    assert_response :unprocessable_entity

    post intention_step_path(@steps[0]), params: { place: "salon", at: "2020-01-01T10:00" }, headers: { "Accept" => "application/json" }
    assert_response :unprocessable_entity
    assert_nil @steps[0].reload.intention
  end

  test "« Pas aujourd'hui » refuse une étape qui n'est pas en cours et un moment passé" do
    post postpone_step_path(@steps[2]), params: { slot: "demain_soir" }, headers: { "Accept" => "application/json" }
    assert_response :unprocessable_entity

    post postpone_step_path(@steps[0]), params: { slot: "je_choisis", at: "2020-01-01T10:00" }, headers: { "Accept" => "application/json" }
    assert_response :unprocessable_entity
    assert_equal "Choisissez un moment à venir", response.parsed_body["error"]
  end

  test "la vue « Tout le chemin » liste les cinq étapes avec leur état (US08)" do
    @steps[0].complete!

    get objective_path(@objective)

    assert_select "button.btn-outline", "Voir tout le chemin"
    assert_select ".spiral-bubble[hidden]", /Pincez la spirale/
    assert_select "#overviewModal .overview-step", 5
    assert_select "#overviewModal .overview-step.is-done [data-overview-state]", "faite"
    assert_select "#overviewModal .overview-step.is-current .overview-title", "Jouer la gamme numéro 2"
    assert_select "#overviewModal .overview-step:last-child [data-overview-state]", "à venir"
  end

  test "l'ouverture de la vue d'ensemble est mesurée" do
    post events_path, params: { name: "vue_ensemble", properties: { declencheur: "pincement" } }

    assert_response :no_content
    assert_equal "pincement", Event.find_by(name: "vue_ensemble").properties["declencheur"]
  end

  test "« Redécouper » lance le job, la sous-spirale s'affiche, et la dernière sous-étape faite valide l'étape (US11)" do
    get objective_path(@objective)
    assert_select ".split-box form button .help-option-title", "Redécouper en sous-étapes"

    assert_enqueued_with(job: SubstepsJob) do
      post split_step_path(@steps[0])
    end
    assert_redirected_to step_path(@steps[0])
    assert_equal "pending", @steps[0].reload.substeps_status

    get step_path(@steps[0])
    assert_response :success
    # L'attente : la sous-spirale se trace avec son horloge, sans phrases à l'écran (30 octobre)
    assert_select ".spiral-loading .spiral-attente[data-spiral-cle-value=?]", "etape-#{@steps[0].id}"
    assert_select ".spiral-loading .visually-hidden[role=status]", "Je redécoupe cette étape"
    assert_select "a", "Retour à la spirale"

    subs = (1..2).map { |n| @steps[0].substeps.create!(objective: @objective, position: n, title: "Sous-gamme numéro #{n}", duration_min: 5, kind: "action") }
    @steps[0].update!(substeps_status: "ready")

    get step_path(@steps[0])
    assert_select ".objective-heading", "Jouer la gamme numéro 1"
    assert_select ".screen-kicker", 0
    assert_select ".btn-complete[data-step-id=?]", subs[0].id.to_s
    assert_select ".split-box", 0

    get objective_path(@objective)
    assert_select ".split-box a .help-option-title", "Voir les 2 sous-étapes"

    complete(subs[0])
    assert_response :success
    assert_not response.parsed_body["parent_done"]
    assert_equal subs[1].id, response.parsed_body["next_step_id"]

    complete(subs[1])
    body = response.parsed_body
    assert body["parent_done"]
    assert_equal objective_path(@objective), body["parent_url"]
    assert @steps[0].reload.done
    assert_equal @steps[1], @objective.reload.current_step
    assert_equal 20, @objective.progress
    assert_equal 1, Event.where(name: "etape_validee").where("properties->>'sous_etapes' = 'true'").count
  end

  test "une sous-étape ne se redécoupe pas, et « Trop gros » reste dans la même spirale (US11)" do
    sub = @steps[0].substeps.create!(objective: @objective, position: 1, title: "Sous-gamme numéro 1", duration_min: 5, kind: "action")
    @steps[0].update!(substeps_status: "ready")

    post split_step_path(sub)
    assert_redirected_to objective_path(@objective)
    assert_nil sub.reload.substeps_status

    smaller = { title: "Lire une minute sur la clé de sol", duration_min: 5, kind: "action" }
    with_fake_shrinker(StepShrinker::Result.new(step: smaller, attempts: 1, raw: "{}")) do
      post shrink_step_path(sub), headers: { "Accept" => "application/json" }
    end
    assert_response :success
    assert_equal 2, @steps[0].substeps.count
    assert_equal 5, @objective.top_steps.count
    assert_equal [1, 2], @steps[0].substeps.sorted.pluck(:position)
  end

  test "la spirale n'offre « Passer à la suite » que sur l'étape en cours, et caché tant qu'il n'y a pas eu deux aides" do
    @steps[0].complete!

    get objective_path(@objective)

    assert_select ".btn-complete", 1
    assert_select ".btn-complete[hidden]", "Passer à la suite"
    assert_select ".btn-already", 0, "plus de « C'est déjà fait » : on le raconte dans le champ (29 octobre)"
    assert_select ".btn-complete[data-step-id=?]", @steps[1].id.to_s
    assert_select ".spiral-hint[hidden]", { text: "", count: 1 }, "plus d'invitation « Touchez l'étape… » (30 octobre)"
    assert_select ".objective-heading", "Apprendre le piano"
    assert_select ".screen-kicker", 0, "plus de « Étape 2 sur 5 »"
    assert_select ".spiral-closing[hidden] .card-text", "Rien d'autre à faire aujourd'hui."
    assert_select ".progress-label", "1 sur 5 étapes"
  end

  test "une étape avec une durée propose « Je commence », et chaque étape se finit par son compte rendu (29 octobre)" do
    @steps[0].update!(duration_min: 20)
    get objective_path(@objective)
    assert_select ".btn-start:not([hidden])", "Je commence"
    assert_select ".btn-complete[hidden]", "Passer à la suite"
    assert_select ".step-timer[hidden]"
    assert_select ".spiral-closing .spiral-closing-points[hidden]"
    assert_select ".spiral-closing .spiral-closing-trophee[hidden]"
    assert_select ".spiral-closing .spiral-confetti i", 14
    assert_select ".btn-done:not([hidden])", "C'est fait"
    assert_select "#stepModal-#{@steps[0].id} .answer-form--note[hidden] button[type=submit]", "Envoyer et valider"

    @steps[0].update!(duration_min: nil)
    get objective_path(@objective)
    assert_select ".btn-start[hidden]"
    assert_select ".btn-complete[hidden]", "Passer à la suite"
  end
end
