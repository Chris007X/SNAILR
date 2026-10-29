require "test_helper"

# Marques partenaires exemple et page Points (29 octobre)
class PartenairesTest < ActionDispatch::IntegrationTest
  setup do
    get root_path
    @user = User.last
  end

  test "l'autocomplétion joint la marque de la catégorie, jamais pour une personne mineure" do
    get recherche_path(q: "piano"), headers: { "Accept" => "application/json" }
    objectif = response.parsed_body["objectifs"].find { |o| o["texte"] == "Apprendre le piano" }
    assert_nil objectif["partenaire"], "mineur par défaut : rien"

    @user.update!(majeur: true)
    get recherche_path(q: "piano"), headers: { "Accept" => "application/json" }
    partenaire = response.parsed_body["objectifs"].find { |o| o["texte"] == "Apprendre le piano" }["partenaire"]
    assert_equal "clavier-et-co", partenaire["slug"]
    assert_equal "promo", partenaire["offre"]
    assert_equal "-30 %", partenaire["bulle"]
    assert_equal partenaire_path("clavier-et-co"), partenaire["url"]

    get recherche_path(q: "sport"), headers: { "Accept" => "application/json" }
    partenaire = response.parsed_body["objectifs"].find { |o| o["texte"] == "Reprendre le sport en douceur" }["partenaire"]
    assert_equal "cadeau", partenaire["offre"]
    assert_equal "Cadeau", partenaire["bulle"]
  end

  test "la page d'une marque montre l'offre, les points requis et le manque, et mesure la visite" do
    get partenaire_path("foulee")
    assert_redirected_to accueil_path, "mineur : renvoyé à l'accueil"

    @user.update!(majeur: true, total_xp: 20)
    get partenaire_path("foulee")
    assert_response :success
    assert_select "h1.partner-name", "Foulée"
    assert_select ".brand-menu .brand-menu-item", 6, "la liste déroulante des marques"
    assert_select ".brand-menu .brand-menu-item.is-current .list-title", "Foulée"
    assert_select ".partner-logo[style*=?]", "--brand: #F0268A"
    assert_select ".partner-bubble", /Cadeau/
    assert_select ".gauge-label", "20 sur 120 points"
    assert_select ".partner-status", /Encore 100 points/
    assert_select "a[href=?]", realisations_path(anchor: "bareme")
    event = Event.find_by(name: "partenaire_vu")
    assert_equal "foulee", event.properties["marque"]
    assert_equal 120, event.properties["points_requis"]

    @user.update!(total_xp: 150)
    get partenaire_path("foulee")
    assert_select ".partner-status--ok", /Débloqué/

    get partenaire_path("inconnue")
    assert_response :not_found
  end

  test "une marque par catégorie, toutes valides" do
    slugs = ObjectifRecommande.categories.map(&:slug)
    assert_equal slugs.sort, MarquePartenaire.all.map(&:categorie).sort
    MarquePartenaire.all.each do |m|
      assert m.promo? ^ m.cadeau?, "#{m.slug} : promo ou cadeau"
      assert m.points.positive?
    end
  end

  test "Réalisations porte le total, le barème avec la preuve dès l'étape 3, et les points gagnés par étape" do
    objective = @user.objectives.create!(title: "Courir", status: :in_progress, categorie: "bouger")
    objective.make_principal!
    (1..5).each { |i| objective.steps.create!(position: i, title: "Étape #{i}") }
    objective.steps.find_by(position: 1).update!(done: true, xp_reward: 20)
    @user.update!(total_xp: 20)

    get points_path
    assert_redirected_to realisations_path(anchor: "bareme")

    get realisations_path
    assert_response :success
    assert_select ".points-total-value", "20"
    assert_select ".bareme-row", 5
    assert_select ".bareme-row--proof", 3
    assert_select ".bareme-row:first-child .bareme-title", /moins de 30 minutes/
    assert_select ".realisation-points", "20 pts"
    assert_select ".step-points", "+20 pts"
    assert_select "a.btn-secondary[href=?]", partenaires_path, 0, "mineur : pas de lien vers les partenaires"

    @user.update!(majeur: true)
    get realisations_path
    assert_select "a.btn-secondary[href=?]", partenaires_path
  end

  test "l'onglet Partenaires liste les marques avec leur offre et les points, jamais pour une personne mineure" do
    get partenaires_path
    assert_response :success
    assert_select ".partner-item", 0
    assert_select ".card-title", "Réservé aux personnes majeures"

    @user.update!(majeur: true, total_xp: 70)
    get partenaires_path
    assert_select ".tabbar-item.is-active[href=?]", partenaires_path
    assert_select ".partner-item", 6
    assert_select ".partner-item[href=?] .partner-item-points", partenaire_path("clavier-et-co"), "Débloqué"
    assert_select ".partner-item[href=?] .partner-item-points", partenaire_path("foulee"), "120 points · encore 50"
  end
end
