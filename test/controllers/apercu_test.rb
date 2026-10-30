require "test_helper"

# L'aperçu du parcours (30 octobre, premier test utilisateur) : un mot-clé par étape, et à la première visite d'un défi
# pas encore commencé, l'arrivée puis la carte « Prêt pour l'étape 1 ? ».
class ApercuTest < ActionDispatch::IntegrationTest
  test "le mot-clé d'une étape vient de l'IA ou du catalogue, sinon de son intitulé" do
    assert_equal "Trois raisons", Step.mot_cle_de("Lister trois raisons personnelles de vouloir apprendre le piano")
    assert_equal "Fiche explicative", Step.mot_cle_de("Lire une fiche explicative sur la disposition des notes")
    assert_nil Step.mot_cle_de("")

    step = Step.new(title: "Jouer la gamme de do", mot_cle: "Gamme de do")
    assert_equal "Gamme de do", step.mot_cle_affiche
    step.mot_cle = nil
    assert_equal "Gamme do", step.mot_cle_affiche
  end

  test "le découpage garde un mot-clé de la bonne longueur et écarte les autres" do
    etapes = [
      { numero: 1, type: "action", intitule: "Placer la main droite sur do-ré-mi", mot_cle: "Main droite", duree_min: 15 },
      { numero: 2, type: "lecture", intitule: "Lire trois minutes sur la clé de sol", mot_cle: "Un mot-clé bien trop long pour un aperçu", duree_min: 5 },
      { numero: 3, type: "action", intitule: "Jouer la gamme de do à deux mains", duree_min: 20 },
      { numero: 4, type: "quiz", intitule: "Répondre à trois questions sur les notes", mot_cle: "Quiz", duree_min: 2 },
      { numero: 5, type: "defi", intitule: "Jouer une mélodie simple en dix minutes", mot_cle: "Mélodie", duree_min: 10 }
    ]
    chat = ObjectiveSplitterTest::FakeChat.new({ etapes: etapes }.to_json)
    result = ObjectiveSplitter.new("Apprendre le piano", chat: chat).call

    assert result.success?, result.error
    assert_equal ["Main droite", nil, nil, "Quiz", "Mélodie"], result.steps.map { |s| s[:mot_cle] }
  end

  test "chaque étape du catalogue pré-découpé a son mot-clé" do
    defis = YAML.load_file(CatalogueDecoupe::PATH).fetch("defis")
    etapes = defis.values.flat_map { |d| d["etapes"] }
    sans = etapes.reject { |e| Step::MOT_CLE_LONGUEUR.cover?(e["mot_cle"].to_s.length) }
    assert_empty sans.map { |e| e["intitule"] }

    CatalogueDecoupe.avec("apprendre le piano" => defis.fetch("apprendre le piano")) do
      assert_equal defis["apprendre le piano"]["etapes"].first["mot_cle"], CatalogueDecoupe.pour("Apprendre le piano").first[:mot_cle]
    end
  end

  test "un défi pas encore commencé prépare l'aperçu, l'arrivée et la carte de départ" do
    passer_bienvenue
    objective = User.last.objectives.create!(title: "Apprendre le piano", status: :in_progress, categorie: "apprendre")
    objective.steps.create!(position: 1, title: "Jouer la gamme de do", duration_min: 15, kind: "action", mot_cle: "Gamme de do")
    objective.steps.create!(position: 2, title: "Lire trois minutes sur la clé de sol", duration_min: 45, kind: "lecture")

    get objective_path(objective)
    assert_select ".spiral-wrap[data-spiral-apercu-value=true]"
    assert_select ".spiral-stage button.spiral-rejouer", 1
    assert_match "Gamme de do", css_select("#spiral-container").first["data-steps"]
    assert_match "Trois minutes", css_select("#spiral-container").first["data-steps"]

    assert_select ".spiral-sous .spiral-legende[hidden][aria-live=polite] + .gauge", 1, "la légende prend la place de la jauge, sous la spirale"
    assert_select ".spiral-arrivee[hidden]" do
      assert_select ".spiral-arrivee-titre", "Apprendre le piano"
      assert_select ".spiral-arrivee-meta", "2 étapes · 1 h"
      assert_select ".spiral-arrivee-emoji", "📚"
    end
    assert_select ".apercu-depart[hidden]" do
      assert_select ".card-title", "Prêt pour l'étape 1 ?"
      assert_select ".card-text", "Jouer la gamme de do"
      assert_select "button[data-action='spiral#commencer']", "Je commence"
      assert_select "button[data-bs-target='#overviewModal']", "Voir tout le chemin"
    end
  end

  test "une fois une étape faite, plus d'aperçu automatique ni de carte de départ, mais l'animation se revoit" do
    passer_bienvenue
    objective = User.last.objectives.create!(title: "Apprendre le piano", status: :in_progress)
    step = objective.steps.create!(position: 1, title: "Jouer la gamme de do")
    objective.steps.create!(position: 2, title: "Lire trois minutes sur la clé de sol")
    step.complete!

    get objective_path(objective)
    assert_select ".spiral-wrap[data-spiral-apercu-value=false]"
    assert_select ".apercu-depart", 0
    assert_select ".spiral-stage button.spiral-rejouer[data-action='spiral#rejouer'][aria-label=?]", "Revoir l'animation du chemin"
    assert_select ".spiral-legende[hidden]", 1
    assert_select ".spiral-arrivee[hidden]", 1
  end

  test "une sous-spirale n'a pas de bouton pour revoir l'animation" do
    passer_bienvenue
    objective = User.last.objectives.create!(title: "Apprendre le piano", status: :in_progress)
    step = objective.steps.create!(position: 1, title: "Jouer la gamme de do", substeps_status: "ready")
    step.substeps.create!(objective: objective, position: 1, title: "Poser la main droite")

    get step_path(step)
    assert_select ".spiral-wrap", 1
    assert_select ".spiral-rejouer", 0
  end

  test "« Où et quand » propose d'y aller maintenant, avant le lieu et le moment" do
    passer_bienvenue
    objective = User.last.objectives.create!(title: "Apprendre le piano", status: :in_progress)
    objective.steps.create!(position: 1, title: "Jouer la gamme de do")
    objective.steps.create!(position: 2, title: "Lire trois minutes sur la clé de sol")

    get objective_path(objective)
    assert_select ".intention-form[hidden]" do
      assert_select "button.btn-primary[data-action='spiral#maintenant']", "Maintenant, c'est parti"
      assert_select ".intention-ou + .intention-fields", 1
      assert_select "button[type=submit].btn-secondary", "Enregistrer"
    end

    assert_difference -> { Event.where(name: "intention_maintenant").count }, 1 do
      post events_path, params: { name: "intention_maintenant", properties: { etape_id: "12" } }
    end
  end

  test "le navigateur peut noter l'aperçu vu ou passé" do
    passer_bienvenue
    assert_difference -> { Event.where(name: "apercu_vu").count }, 1 do
      post events_path, params: { name: "apercu_vu", properties: { complet: "false", etapes: "5" } }
    end
    assert_difference -> { Event.where(name: "animation_rejouee").count }, 1 do
      post events_path, params: { name: "animation_rejouee", properties: { etapes: "5", faites: "1" } }
    end
  end
end
