require "test_helper"

# Marques partenaires exemple, modèle « défis soutenus » (29 octobre) : une marque soutient quelques défis du catalogue,
# son cadeau se débloque quand la personne en termine un. Jamais pour une personne mineure. Pas de monnaie affichée.
class PartenairesTest < ActionDispatch::IntegrationTest
  setup do
    get root_path
    @user = User.last
    @user.update!(majeur: false) # majeur par défaut depuis le 30 déc. 2026 : ces tests partent d'une personne mineure
  end

  test "l'autocomplétion ne joint une marque qu'aux défis soutenus, jamais pour une personne mineure" do
    get recherche_path(q: "piano"), headers: { "Accept" => "application/json" }
    piano = response.parsed_body["objectifs"].find { |o| o["texte"] == "Apprendre le piano" }
    assert_nil piano["partenaire"], "mineur par défaut : rien"

    @user.update!(majeur: true)
    get recherche_path(q: "a"), headers: { "Accept" => "application/json" }
    objectifs = response.parsed_body["objectifs"]
    piano = objectifs.find { |o| o["texte"] == "Apprendre le piano" }["partenaire"]
    assert_equal "clavier-et-co", piano["slug"]
    assert_equal "Clavier & Co", piano["nom"]
    assert_equal partenaire_path("clavier-et-co"), piano["url"]
    assert_equal "#3A3480", piano["couleur"]
    espagnol = objectifs.find { |o| o["texte"] == "Parler espagnol en voyage" }
    assert_nil espagnol["partenaire"], "un défi non soutenu n'a pas de marque"
  end

  test "pour le tri de l'accueil, chaque défi proposé donne sa durée totale ; trois tris : + courts, + longs, Soutenus (30 octobre)" do
    etapes = (1..5).map { |i| { "numero" => i, "type" => "action", "intitule" => "Étape #{i}", "duree_min" => i * 10 } }
    CatalogueDecoupe.avec({ "apprendre le piano" => { "titre" => "Apprendre le piano", "categorie" => "apprendre", "etapes" => etapes } }) do
      get recherche_path(q: "piano"), headers: { "Accept" => "application/json" }
    end
    piano = response.parsed_body["objectifs"].find { |o| o["texte"] == "Apprendre le piano" }
    assert_equal 150, piano["duree_min"], "10 + 20 + 30 + 40 + 50 minutes"
    assert_not piano.key?("choisis"), "plus de compte des choix"

    get recherche_path(q: "espagnol"), headers: { "Accept" => "application/json" }
    assert_nil response.parsed_body["objectifs"].first["duree_min"], "pas pré-découpé (catalogue désactivé dans les tests) : durée inconnue"

    passer_bienvenue(majeur: true)
    get accueil_path
    assert_equal ["+ courts", "+ longs", "Soutenus"], css_select(".search-panel[hidden] .search-sort[hidden] .search-sort-option").map(&:text)
    assert_select ".search-sort-option[data-tri=soutenus]", "Soutenus"
    assert_select ".search-sort-option", { text: "Suggérés", count: 0 }
  end

  test "la page d'une marque montre ses défis soutenus, l'état de chacun, le cadeau débloqué quand l'un est terminé" do
    get partenaire_path("foulee")
    assert_redirected_to accueil_path, "mineur : renvoyé à l'accueil"

    @user.update!(majeur: true)
    get partenaire_path("foulee")
    assert_response :success
    assert_select "h1.partner-name", "Foulée"
    assert_select ".brand-menu .brand-menu-item", 6, "la liste déroulante des marques"
    assert_select ".brand-menu .brand-menu-item.is-current .list-title", "Foulée"
    assert_select ".partner-logo[style*=?]", "--brand: #F0268A"
    assert_select ".defi-soutenu", 2
    assert_select ".defi-soutenu form button", { text: "Je me lance", count: 2 }
    assert_select ".partner-status", /Terminez l'un des défis/
    assert_select ".gauge", 0, "plus de jauge de points"
    assert_not Event.find_by(name: "partenaire_vu").properties["debloquee"]

    en_cours = @user.objectives.create!(title: "Courir 5 kilomètres sans m'arrêter", status: :in_progress, categorie: "bouger")
    get partenaire_path("foulee")
    assert_select ".defi-soutenu a[href=?]", objective_path(en_cours), text: "Reprendre"

    en_cours.update!(status: :completed)
    get partenaire_path("foulee")
    assert_select ".defi-soutenu .defi-etat.is-done", "✓ Terminé"
    assert_select ".partner-status--ok", /Cadeau débloqué/

    get partenaire_path("inconnue")
    assert_response :not_found
  end

  test "une marque par catégorie, deux défis du catalogue chacune, douze en tout : une minorité choisie" do
    slugs = ObjectifRecommande.categories.map(&:slug)
    assert_equal slugs.sort, MarquePartenaire.all.map(&:categorie).sort
    catalogue = ObjectifRecommande.objectifs.map { |o| ObjectifRecommande.normalize(o.texte) }
    MarquePartenaire.all.each do |m|
      assert m.promo? ^ m.cadeau?, "#{m.slug} : promo ou cadeau"
      assert m.couleur.present?
      assert_equal 2, m.defis_soutenus.size, m.slug
      m.defis_soutenus.each { |d| assert_includes catalogue, ObjectifRecommande.normalize(d), "#{d} n'est pas au catalogue" }
    end
    assert_equal 12, MarquePartenaire.defis_soutenus.size
    assert_equal "Potager Urbain", MarquePartenaire.pour_defi("  démarrer UN compost ").nom
    assert_nil MarquePartenaire.pour_defi("Apprendre le piano à mon chat")
  end

  test "Réalisations : les points et le palier pour une personne majeure, jamais pour une personne mineure (29 octobre)" do
    objective = @user.objectives.create!(title: "Courir", status: :in_progress, categorie: "bouger")
    (1..5).each { |i| objective.steps.create!(position: i, title: "Étape #{i}") }
    objective.steps.find_by(position: 1).update!(done: true, xp_reward: 20)
    @user.update!(total_xp: 20)

    get points_path
    assert_redirected_to realisations_path

    get realisations_path
    assert_response :success
    assert_select ".progress-counts", "1 étape faite · 0 défi terminé"
    assert_select ".progress-palier", 0, "sans points visibles pour une personne mineure"
    assert_select ".points-total-value", 0
    assert_select ".bareme", 0
    assert_select ".step-points", 0

    @user.update!(majeur: true)
    get realisations_path
    assert_select ".progress-palier", "Palier 1 : premier pas"
    assert_select ".progress-total-value", "20"
    assert_select ".progress-next", "Plus que 40 points avant « en route »"
    assert_select ".progress-note", /ils ne s'échangent pas/
  end

  test "l'onglet Partenaires liste les marques et leurs défis soutenus, jamais pour une personne mineure" do
    get partenaires_path
    assert_response :success
    assert_select ".partner-item", 0
    assert_select ".card-title", "Réservé aux personnes majeures"

    @user.update!(majeur: true)
    get partenaires_path
    assert_select ".tabbar-item.is-active[href=?]", partenaires_path
    assert_select ".screen-kicker", "Défis soutenus"
    assert_select ".partner-item", 6
    assert_select ".defi-soutenu", 12
    assert_select ".partner-item-points", 0, "aucun cadeau débloqué pour l'instant"

    @user.objectives.create!(title: "Démarrer un compost", status: :completed, categorie: "chez-soi")
    get partenaires_path
    assert_select ".partner-item-points.is-ok", { text: "Cadeau débloqué · voir mon code", count: 1 }
    assert_select ".partner-item-points.is-ok a[href=?]", partenaire_path("potager-urbain")

    # Le cadeau est tangible (29 octobre) : le code s'affiche sur la page de la marque, et seulement là où il est débloqué
    get partenaire_path("potager-urbain")
    assert_select ".partner-status--ok"
    assert_select ".partner-code-value", "SNAILR-POTAGER30"
    get partenaire_path("foulee")
    assert_select ".partner-code", 0
  end

  test "le cadeau demande un défi soutenu terminé avec ses preuves, jamais pour une personne mineure (29 octobre)" do
    objective = @user.objectives.create!(title: "Démarrer un compost", status: :in_progress, categorie: "chez-soi")
    step = objective.steps.create!(position: 1, title: "Choisir un bac")

    # « Passer à la suite » sans compte rendu : le défi est terminé, mais pas prouvé
    patch mark_step_as_done_step_path(step), headers: { "Accept" => "application/json" }
    assert_response :success
    assert objective.reload.completed?
    assert_not objective.prouve?
    assert_nil response.parsed_body["cadeau"], "mineur : pas de cadeau"
    assert_nil Event.find_by(name: "cadeau_debloque")

    @user.update!(majeur: true)
    get partenaire_path("potager-urbain")
    assert_select ".partner-code", 0
    assert_select ".partner-status", /Vous avez terminé « Démarrer un compost ». Racontez l'étape passée/
    assert_select ".defi-soutenu a.btn-small[href=?]", objective_path(objective), text: "Terminé · 1 étape à raconter"

    # Raconter l'étape après coup prouve le défi et débloque le cadeau
    step.reponses.create!(contenus: ["Un bac de 20 litres, sur le balcon"], verdict: "acceptee")
    assert objective.prouve?
    get partenaire_path("potager-urbain")
    assert_select ".partner-code-value", "SNAILR-POTAGER30"
    assert_select ".defi-soutenu .defi-etat.is-done", "✓ Terminé"

    # Un défi raconté à chaque étape : le cadeau s'enregistre, une seule fois
    autre = @user.objectives.create!(title: "Faire pousser des herbes aromatiques sur mon balcon", status: :in_progress, categorie: "chez-soi")
    step2 = autre.steps.create!(position: 1, title: "Acheter des graines")
    step2.reponses.create!(contenus: ["Des graines de basilic, au marché"], verdict: "acceptee")
    patch mark_step_as_done_step_path(step2), headers: { "Accept" => "application/json" }
    cadeau = response.parsed_body["cadeau"]
    assert cadeau["debloque"]
    assert_equal "Potager Urbain", cadeau["nom"]
    assert_equal partenaire_path("potager-urbain"), cadeau["url"]
    assert_equal "Trophée Maison", response.parsed_body["trophee"]
    event = Event.find_by(name: "cadeau_debloque")
    assert_equal "potager-urbain", event.properties["marque"]
    assert_equal autre.id, event.properties["objectif_id"]
    patch mark_step_as_done_step_path(step2), headers: { "Accept" => "application/json" }
    assert_equal 1, Event.where(name: "cadeau_debloque").count
  end
end
