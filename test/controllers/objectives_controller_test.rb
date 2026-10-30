require "test_helper"

class ObjectivesControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  CATALOGUE = {
    "apprendre le piano" => {
      "titre" => "Apprendre le piano", "categorie" => "apprendre",
      "etapes" => [
        { "numero" => 1, "type" => "action", "intitule" => "Placer la main droite sur do-ré-mi et les jouer dix fois", "duree_min" => 15 },
        { "numero" => 2, "type" => "lecture", "intitule" => "Lire trois minutes sur la clé de sol", "duree_min" => 5 },
        { "numero" => 3, "type" => "action", "intitule" => "Jouer la gamme de do à deux mains", "duree_min" => 20 },
        { "numero" => 4, "type" => "quiz", "intitule" => "Répondre à trois questions sur les notes", "duree_min" => 2 },
        { "numero" => 5, "type" => "defi", "intitule" => "Jouer une mélodie simple en dix minutes", "duree_min" => 10 }
      ]
    }
  }.freeze

  test "un défi du catalogue s'ouvre tout de suite, sans appel à l'IA (29 octobre)" do
    passer_bienvenue
    CatalogueDecoupe.avec(CATALOGUE) do
      assert_no_enqueued_jobs(only: LlmResponseJob) do
        post objectives_path, params: { objective: { title: "Apprendre le piano", categorie: "apprendre" }, source: "app" }
      end
      objective = Objective.last
      assert_redirected_to objective_path(objective)
      assert_equal "in_progress", objective.status
      assert_equal 5, objective.steps.count
      assert_equal "Placer la main droite sur do-ré-mi et les jouer dix fois", objective.current_step.title
      event = Event.where(name: "decoupage_recu").last
      assert_equal "catalogue", event.properties["source"]
      assert_equal 0, event.properties["delai_ms"]

      assert_enqueued_with(job: LlmResponseJob) do
        post objectives_path, params: { objective: { title: "Un défi à moi, hors catalogue" } }
      end
    end
  end

  include ActiveJob::TestHelper

  test "la saisie est accessible sans compte et crée un visiteur anonyme" do
    assert_difference("User.count", 1) do
      get new_objective_path
    end
    assert_redirected_to bienvenue_path, "la première fois, l'entrée passe avant la saisie"

    passer_bienvenue
    get new_objective_path
    assert_response :success
    assert_select "label[for=objective-search]", "Mon défi, en une phrase"
    assert_select "button[type=submit]", "Je me lance"
    assert User.last.anonymous?
    assert cookies[:snailr_uid].present?
  end

  test "le visiteur est reconnu à sa deuxième visite" do
    get new_objective_path
    assert_no_difference("User.count") do
      get new_objective_path
    end
  end

  test "un défi vide affiche une erreur à côté du champ" do
    assert_no_difference("Objective.count") do
      post objectives_path, params: { objective: { title: "   " } }
    end

    assert_response :unprocessable_entity
    assert_select "#objective-title-error", text: "Écrivez votre défi en une phrase"
    assert_select "input#objective-search[aria-invalid=true]"
  end

  test "un défi de plus de 200 caractères est refusé" do
    post objectives_path, params: { objective: { title: "a" * 201 } }

    assert_response :unprocessable_entity
    assert_select "#objective-title-error", text: "200 caractères au plus"
  end

  test "au retour, la racine ouvre la spirale du défi principal en cours" do
    passer_bienvenue
    get root_path
    assert_response :success
    assert_select "h1.home-title", /Quel défi\s+aujourd'hui\u00a0\?/

    objective = User.last.objectives.create!(title: "Apprendre le piano", status: :in_progress)
    objective.make_principal!

    get root_path
    assert_redirected_to objective_path(objective)
  end

  test "quand le principal est terminé, la racine propose un autre défi" do
    get root_path
    objective = User.last.objectives.create!(title: "Apprendre le piano", status: :completed)
    objective.make_principal!

    get root_path
    assert_response :success
    assert_select ".notice", "Défi terminé. Un autre ?"
  end

  test "un nouveau défi devient le principal à la place de l'ancien" do
    get root_path
    first = User.last.objectives.create!(title: "Courir", status: :in_progress)
    first.make_principal!

    post objectives_path, params: { objective: { title: "Apprendre le piano" } }

    assert Objective.last.principal
    assert_not first.reload.principal
    assert_equal 1, User.last.objectives.principal.count
  end

  test "« Mes défis » : le principal en haut, l'ordre se choisit par appui long, et la carte du haut devient le principal (29 octobre)" do
    get root_path
    user = User.last
    older = user.objectives.create!(title: "Courir", status: :in_progress, created_at: 2.days.ago)
    newer = user.objectives.create!(title: "Apprendre le piano", status: :in_progress)
    third = user.objectives.create!(title: "Écrire un poème", status: :in_progress, created_at: 1.day.ago)
    older.make_principal!

    get objectives_path
    assert_response :success
    assert_select ".screen-kicker", "Mes défis"
    assert_select ".objective-list[data-controller=sortable][data-sortable-url-value=?]", ordonner_objectives_path
    assert_select ".objective-list-hint", 0, "pas de phrase d'aide : le geste se découvre"
    assert_equal ["Courir", "Apprendre le piano", "Écrire un poème"], css_select(".objective-card .objective-title").map(&:text)
    assert_select ".objective-card:first-child .objective-badge", "Défi principal"
    assert_select "form button", { text: "Rendre principal", count: 0 }, "plus de bouton : l'ordre suffit"
    assert_select "a.btn-primary", { text: "Nouveau défi", count: 0 }, "le + de la barre suffit"
    assert_select "#soumettre", 0, "plus de « Proposer un défi » (30 octobre)"

    patch ordonner_objectives_path, params: { ids: [third.id, older.id, newer.id] }
    assert_response :no_content
    assert third.reload.principal, "la carte du haut devient le principal"
    assert_not older.reload.principal
    assert_equal [1, 2, 3], [third, older, newer].map { |o| o.reload.rang }
    assert_equal "ordre", Event.find_by(name: "objectif_principal_change").properties["par"]

    get objectives_path
    assert_equal ["Écrire un poème", "Courir", "Apprendre le piano"], css_select(".objective-card .objective-title").map(&:text)
    get root_path
    assert_redirected_to objective_path(third)

    # Les défis d'une autre personne sont ignorés
    autre = User.create!(anonymous_token: SecureRandom.uuid).objectives.create!(title: "Pas à moi", status: :in_progress)
    patch ordonner_objectives_path, params: { ids: [autre.id, newer.id] }
    assert_nil autre.reload.rang
    assert newer.reload.principal
  end

  test "« Mes défis » montre l'avancée en texte et en jauge, et la date de la dernière étape (US14)" do
    get root_path
    user = User.last
    started = user.objectives.create!(title: "Apprendre le piano", status: :in_progress)
    (1..5).each { |n| started.steps.create!(position: n, title: "Jouer la gamme numéro #{n}") }
    started.steps.sorted.first(2).each { |s| s.update!(done: true, done_at: Time.zone.parse("2026-10-27 18:00")) }
    untouched = user.objectives.create!(title: "Courir", status: :in_progress)
    untouched.steps.create!(position: 1, title: "Marcher dix minutes")

    get objectives_path

    assert_select ".objective-card", 2
    assert_select ".objective-progress", "2 sur 5 étapes faites"
    assert_select ".objective-fill[style=?]", "width: 40%"
    assert_select ".objective-status", /Dernière étape faite le mardi 27 octobre/
    assert_select ".objective-progress", "0 sur 1 étapes faites"
    assert_select ".objective-status", /Aucune étape faite/
    assert_select ".objective-track[aria-hidden=true]", 2
    assert_no_match(/\d+ %/, response.body)
  end

  test "plus de limite au nombre de défis ouverts : un sixième défi se crée (29 octobre)" do
    get root_path
    user = User.last
    5.times { |i| user.objectives.create!(title: "Défi #{i}", status: :in_progress) }
    user.objectives.create!(title: "Fini", status: :completed)

    post objectives_path, params: { objective: { title: "Un sixième défi ouvert" } }
    assert_redirected_to objective_path(Objective.last)
    assert_equal 7, user.objectives.count
    assert_equal 6, user.objectives.open.count

    get objectives_path
    assert_select "a.btn-primary", 0
    assert_select ".objective-card", 6, "le défi terminé est dans Réalisations"
    assert_select ".note", { text: /défis ouverts/, count: 0 }
  end

  test "le mot SnailR mène à l'accueil depuis tout écran, et l'accueil réunit saisie et Mes défis (US26)" do
    get root_path
    objective = User.last.objectives.create!(title: "Apprendre le piano", status: :in_progress)
    objective.make_principal!
    objective.steps.create!(position: 1, title: "Jouer la gamme de do")

    [objective_path(objective), objectives_path, compte_path, partenaires_path].each do |path|
      get path
      assert_select "a.brand-link[href=?]", accueil_path, { count: 1 }, "lien SnailR absent sur #{path}"
    end

    get accueil_path
    assert_response :success
    assert_select "h1.home-title", /Quel défi\s+aujourd'hui\u00a0\?/
    assert_select "a.btn-secondary[href=?]", objectives_path, { text: "Mes défis", count: 0 }, "Mes défis passe par le menu"
    assert_select ".tabbar-item.is-center[href=?]", accueil_path

    # La racine garde la règle Q1 : au retour, la spirale du principal
    get root_path
    assert_redirected_to objective_path(objective)

    # Créer un autre défi ne touche pas au premier
    post objectives_path, params: { objective: { title: "Courir" } }
    assert_equal "in_progress", objective.reload.status
    assert_equal 1, objective.steps.count
  end

  test "la recherche de l'accueil répond en JSON et un défi recommandé garde sa catégorie (US22)" do
    passer_bienvenue
    get accueil_path
    assert_select "input#objective-search[role=combobox][aria-controls=search-results]"
    assert_select "label[for=objective-search]", "Mon défi, en une phrase"
    assert_select ".search-categories .chip", 6
    assert_select ".search-empty[hidden]", /Aucune idée trouvée/

    get recherche_path(q: "sport"), headers: { "Accept" => "application/json" }
    assert_response :success
    body = response.parsed_body
    assert_includes body["objectifs"].map { |o| o["texte"] }, "Reprendre le sport en douceur"

    get recherche_path(q: "", categorie: "avenir"), headers: { "Accept" => "application/json" }
    assert_equal 12, response.parsed_body["objectifs"].size

    post objectives_path, params: { objective: { title: "Reprendre le sport en douceur", categorie: "bouger" }, source: "app" }
    objective = Objective.last
    assert_equal "bouger", objective.categorie
    event = Event.find_by(name: "objectif_recommande_choisi")
    assert_equal "bouger", event.properties["categorie"]
    assert_equal "app", event.properties["source"]

    post objectives_path, params: { objective: { title: "Un défi à moi", categorie: "inventee" } }
    assert_nil Objective.last.categorie, "une catégorie inconnue n'est pas gardée"
  end

  test "un défi se supprime depuis Mes défis, avec ses étapes, et les autres restent" do
    get root_path
    user = User.last
    kept = user.objectives.create!(title: "Courir", status: :in_progress)
    gone = user.objectives.create!(title: "Apprendre le piano", status: :in_progress)
    gone.steps.create!(position: 1, title: "Jouer la gamme de do")

    get objectives_path
    # Supprimer reste possible, mais rangé dans le petit menu « ⋯ » de la carte (30 octobre)
    assert_select ".objective-card details.objective-more[data-controller=menu] summary.objective-more-toggle[aria-label=?]", "Plus d'options pour « Apprendre le piano »"
    assert_select "details.objective-more form[action=?] button.objective-more-item", objective_path(gone), text: "Supprimer ce défi"
    assert_select "form[action=?][data-turbo-confirm]", objective_path(gone)
    assert_select ".btn-delete", 0, "plus de grand bouton Supprimer"

    delete objective_path(gone)
    assert_redirected_to objectives_path
    assert_nil Objective.find_by(id: gone.id)
    assert_equal 0, Step.where(objective_id: gone.id).count
    assert kept.reload
    assert_equal 1, Event.find_by(name: "objectif_supprime").properties["objectifs_restants"]

    other = User.create!(anonymous_token: SecureRandom.uuid).objectives.create!(title: "Pas à moi")
    delete objective_path(other)
    assert_response :not_found
  end

  test "chaque défi a une icône de partage, et le lien partagé ouvre l'accueil avec le défi écrit" do
    get root_path
    objective = User.last.objectives.create!(title: "Apprendre le piano", status: :in_progress)

    get objectives_path
    assert_select "button.btn-icon[data-controller=share][aria-label=?]", "Partager « Apprendre le piano »"
    assert_select "button.btn-icon[data-share-url-value=?]", accueil_url(objectif: "Apprendre le piano")

    get accueil_path(objectif: "Apprendre le piano")
    assert_select "input#objective-search[value=?]", "Apprendre le piano"

    post events_path, params: { name: "objectif_partage", properties: { objectif_id: objective.id, via: "lien_copie" } }
    assert_response :no_content
    assert_equal "lien_copie", Event.find_by(name: "objectif_partage").properties["via"]
  end

  test "un défi valide est créé puis découpé en tâche de fond" do
    assert_enqueued_with(job: LlmResponseJob) do
      post objectives_path, params: { objective: { title: "  Apprendre le piano  " } }
    end

    objective = Objective.last
    assert_equal "Apprendre le piano", objective.title
    assert objective.user.anonymous?
    assert_redirected_to objective_path(objective)
  end

  # La petite croix du soutien (30 octobre) : le bandeau se ferme pour ce défi, la fermeture est comptée une fois
  test "le soutien d'une marque au-dessus de la spirale se ferme d'une croix et ne revient plus sur ce défi" do
    passer_bienvenue(majeur: true)
    objective = User.last.objectives.create!(title: "Courir 5 kilomètres sans m'arrêter", status: :in_progress)
    objective.steps.create!(position: 1, title: "Marcher dix minutes d'un bon pas")

    get objective_path(objective)
    assert_select "#spiral-soutien a.spiral-soutien", /Soutenu par\s+Foulée/
    assert_select "#spiral-soutien form[action=?] button[type=submit][aria-label=?]",
                  fermer_soutien_objective_path(objective), "Fermer le soutien de Foulée"

    patch fermer_soutien_objective_path(objective), headers: { "Accept" => "text/vnd.turbo-stream.html" }
    assert_response :success
    assert_includes response.body, 'action="remove"'
    assert_includes response.body, 'target="spiral-soutien"'
    assert objective.reload.soutien_ferme?
    assert_equal({ "objectif_id" => objective.id, "marque" => "foulee" }, Event.find_by(name: "soutien_ferme").properties)

    # Sans JavaScript, le formulaire ramène à la spirale ; fermer deux fois ne compte qu'une fois
    patch fermer_soutien_objective_path(objective)
    assert_redirected_to objective_path(objective)
    assert_equal 1, Event.where(name: "soutien_ferme").count

    get objective_path(objective)
    assert_select ".spiral-soutien", 0

    other = User.create!(anonymous_token: SecureRandom.uuid).objectives.create!(title: "Courir 5 kilomètres sans m'arrêter")
    patch fermer_soutien_objective_path(other)
    assert_response :not_found
    assert_not other.reload.soutien_ferme?
  end
end
