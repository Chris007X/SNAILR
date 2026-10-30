require "test_helper"

# Page Réalisations (US25 ; refaite le 29 octobre) : les défis terminés seulement, chacun avec son trophée, ses points,
# son parcours et ce que chaque étape a rapporté. Les défis en cours sont dans Mes défis.
class RealisationsTest < ActionDispatch::IntegrationTest
  setup do
    get root_path
    @user = User.last
    @user.update!(majeur: true)
  end

  test "Réalisations ne montre que les défis terminés, et Mes défis que les défis en cours" do
    en_cours = @user.objectives.create!(title: "Apprendre le piano", status: :in_progress)
    (1..5).each { |n| en_cours.steps.create!(position: n, title: "Jouer la gamme numéro #{n}") }
    en_cours.steps.sorted.first.update!(done: true, done_at: Time.zone.parse("2026-10-27 18:00"))

    get realisations_path
    assert_response :success
    assert_select ".screen-kicker", "Mes réalisations"
    assert_select ".tabbar-item.is-active[href=?] .tabbar-label", realisations_path, { text: "Réalisations" }, "l'onglet garde son nom court"
    assert_select ".trophee--vide .card-title", /premier trophée/
    assert_select ".trophee--vide a[href=?]", objectives_path, text: "Mes défis"
    assert_select ".trophee .card-title", { text: "Apprendre le piano", count: 0 }, "un défi en cours n'est pas une réalisation"
    assert_select ".segmented", 0, "plus de volets Moi et Trophées"

    courir = @user.objectives.create!(title: "Courir 5 kilomètres", status: :in_progress, categorie: "bouger")
    (1..2).each do |n|
      step = courir.steps.create!(position: n, title: "Sortie #{n}", done: true, done_at: Time.zone.parse("2026-10-2#{n} 10:00"))
      step.reponses.create!(contenus: ["Sortie #{n} faite au parc"], verdict: "acceptee", mot: "Le parc, #{n} fois.")
      Scoring.award!(@user, step, track: false)
    end
    courir.refresh_progress!
    courir.terminer!

    get realisations_path
    assert_select ".trophee", 1
    assert_select ".trophee-emoji", "🏃"
    assert_select ".trophee-nom", "Trophée Mouvement"
    assert_select ".trophee .card-title", "Courir 5 kilomètres"
    assert_select ".trophee .list-meta", /Terminé le .*2 étapes · chaque étape racontée/
    assert_select ".trophee-points strong", "30"
    assert_select ".trophee-bilan", /2 étapes faites, du mercredi 21 octobre au jeudi 22 octobre/
    assert_select ".trophee-etapes summary", "Le détail des 2 étapes et ce qu'elles ont rapporté"
    assert_select ".trophee-etapes .realisation-steps li.is-done", 2
    assert_select ".step-gain", ["+10 points", "+20 points"].first
    assert_select ".step-recompense--badge", "🏅 Badge : première étape faite"
    assert_select ".step-recompense--palier", "⛰️ Palier 1 atteint : premier pas"
    assert_select ".realisation-reponse li", /Sortie 2 faite au parc/
    assert_select ".realisation-mot", "Le parc, 2 fois."
    assert_select ".progress-counts", "3 étapes faites · 1 défi terminé · 1 badge"

    get objectives_path
    assert_select ".objective-card .objective-title", "Apprendre le piano"
    assert_select ".objective-card .objective-title", { text: "Courir 5 kilomètres", count: 0 }, "un défi terminé n'est plus dans Mes défis"
    assert_select ".objective-points", /0 points gagnés · encore 140 à prendre/, "l'étape 1, faite avant les points, ne compte pas"
  end

  test "Mes défis sans défi en cours renvoie vers Réalisations ; une personne mineure ne voit pas de points" do
    @user.objectives.create!(title: "Fini", status: :completed)
    get objectives_path
    assert_select ".objective-card", 0
    assert_select ".note a[href=?]", realisations_path, text: "Mes réalisations"

    @user.update!(majeur: false)
    get realisations_path
    assert_select ".progress-total", 0
    assert_select ".progress-counts", "0 étape faite · 1 défi terminé"
    assert_select ".trophee-points", 0
  end
end
