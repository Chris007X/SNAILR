require "test_helper"

# Page Réalisations (US25)
class RealisationsTest < ActionDispatch::IntegrationTest
  test "la page rassemble les étapes faites avec leur date, les objectifs terminés à part, sans détailler ce qui reste" do
    get root_path
    user = User.last
    assert_select ".tabbar-item", 5, "la barre d'onglets est là dès le départ"

    en_cours = user.objectives.create!(title: "Apprendre le piano", status: :in_progress)
    (1..5).each { |n| en_cours.steps.create!(position: n, title: "Jouer la gamme numéro #{n}") }
    en_cours.steps.sorted.first(2).each { |s| s.update!(done: true, done_at: Time.zone.parse("2026-10-27 18:00")) }
    sub = en_cours.steps.sorted.first.substeps.create!(objective: en_cours, position: 1, title: "Poser la main droite", done: true, done_at: Time.zone.parse("2026-10-27 17:00"))

    termine = user.objectives.create!(title: "Courir", status: :completed)
    termine.steps.create!(position: 1, title: "Marcher dix minutes", done: true, done_at: Time.zone.parse("2026-10-20 10:00"))

    user.objectives.create!(title: "Rien fait", status: :in_progress).steps.create!(position: 1, title: "Commencer")

    get realisations_path
    assert_response :success
    assert_select ".screen-kicker", "Réalisations"
    assert_select ".tabbar-item.is-active[href=?]", realisations_path

    titles = css_select(".realisation .card-title").map(&:text)
    assert_equal 3, titles.size, titles.inspect
    assert_select ".realisation .gauge-label", "2 sur 5"
    assert_select ".realisation-steps li", 2 + 1 + 1, "deux étapes faites et une sous-étape sur le piano, une sur la course, rien sur ce qui reste"
    assert_select ".realisation .list-meta", /Faite le mardi 27 octobre/
    assert_select ".realisation-substeps li", /Sous-étape 1 · Poser la main droite/
    assert_select ".realisation .list-title", { text: "Jouer la gamme numéro 3", count: 0 }, "une étape à faire n'est pas détaillée"
    assert_select ".realisation .card-text", "Aucune étape faite"

    assert_select "h2.screen-kicker", "Objectifs terminés"
    assert_select ".realisation .list-meta", /Faite le mardi 20 octobre/
    assert_no_match(/\d+ %/, response.body)
    assert_select ".gauge-track[aria-hidden=true]", 3
  end

  test "le volet Palmarès classe les objectifs, jamais les personnes, et propose de s'y lancer" do
    get root_path
    a = User.last
    b = User.create!(anonymous_token: SecureRandom.hex(8))
    a.objectives.create!(title: "Courir 5 kilomètres", status: :completed)
    b.objectives.create!(title: "courir 5 kilometres", status: :completed)
    b.objectives.create!(title: "Apprendre le piano", status: :in_progress)
    a.objectives.create!(title: "Apprendre le piano", status: :completed, updated_at: 30.days.ago)

    get realisations_path(vue: "palmares")
    assert_response :success
    assert_select ".segmented-item.is-active", "Palmarès"
    rows = css_select(".palmares-row .card-title").map(&:text)
    assert_equal ["Courir 5 kilomètres", "Apprendre le piano"], rows
    assert_select ".palmares-row:first-child .list-meta", /2 fois terminé · 2 cette semaine/
    assert_select ".palmares-row:nth-child(2) .list-meta", /1 fois terminé · 1 en chemin/
    assert_select ".palmares-go[href=?]", accueil_path(objectif: "Courir 5 kilomètres")
    assert_select ".points-total", 0, "le volet Palmarès ne montre pas mon total"

    get realisations_path
    assert_select ".segmented-item.is-active", "Moi"
    assert_select ".palmares", 0
  end
end
