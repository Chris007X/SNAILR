require "test_helper"

# Page Réalisations (US25)
class RealisationsTest < ActionDispatch::IntegrationTest
  test "la page rassemble les étapes faites avec leur date, les défis terminés à part, sans détailler ce qui reste" do
    get root_path
    user = User.last

    en_cours = user.objectives.create!(title: "Apprendre le piano", status: :in_progress)
    (1..5).each { |n| en_cours.steps.create!(position: n, title: "Jouer la gamme numéro #{n}") }
    en_cours.steps.sorted.first(2).each { |s| s.update!(done: true, done_at: Time.zone.parse("2026-10-27 18:00")) }
    sub = en_cours.steps.sorted.first.substeps.create!(objective: en_cours, position: 1, title: "Poser la main droite", done: true, done_at: Time.zone.parse("2026-10-27 17:00"))

    termine = user.objectives.create!(title: "Courir", status: :completed)
    termine.steps.create!(position: 1, title: "Marcher dix minutes", done: true, done_at: Time.zone.parse("2026-10-20 10:00"))

    user.objectives.create!(title: "Rien fait", status: :in_progress).steps.create!(position: 1, title: "Commencer")

    get realisations_path
    assert_response :success
    assert_select ".tabbar-item", 5, "la barre d'onglets est là dès le départ"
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

    assert_select "h2.screen-kicker", "Défis terminés"
    assert_select ".realisation .list-meta", /Faite le mardi 20 octobre/
    assert_no_match(/\d+ %/, response.body)
    assert_select ".gauge-track[aria-hidden=true]", 3
  end

  test "le volet Trophées montre un trophée par défi terminé, avec son parcours, et remplace le Palmarès (29 octobre)" do
    get root_path
    user = User.last

    get realisations_path(vue: "trophees")
    assert_response :success
    assert_select ".segmented-item.is-active", "Trophées"
    assert_select ".segmented-item", { text: "Palmarès", count: 0 }
    assert_select ".trophee--vide .card-title", /premier trophée/

    courir = user.objectives.create!(title: "Courir 5 kilomètres", status: :in_progress, categorie: "bouger")
    (1..2).each do |n|
      step = courir.steps.create!(position: n, title: "Sortie #{n}", done: true, done_at: Time.zone.parse("2026-10-2#{n} 10:00"))
      step.reponses.create!(contenus: ["Sortie #{n} faite au parc"], verdict: "acceptee")
    end
    courir.refresh_progress!
    courir.terminer!
    assert_equal "Trophée Mouvement", courir.trophee
    assert_match(/2 étapes faites, du mercredi 21 octobre au jeudi 22 octobre/, courir.bilan)
    assert courir.termine_at.present?
    courir.terminer!
    assert_equal 1, Objective.where.not(trophee: nil).count, "une seule fois"

    get realisations_path(vue: "trophees")
    assert_select ".trophee", 1
    assert_select ".trophee-emoji", "🏃"
    assert_select ".trophee-nom", "Trophée Mouvement"
    assert_select ".trophee .card-title", "Courir 5 kilomètres"
    assert_select ".trophee .list-meta", /Terminé le .*2 étapes · chaque étape racontée/
    assert_select ".trophee-bilan", /2 étapes faites/
    assert_select ".palmares", 0

    get realisations_path
    assert_select ".segmented-item.is-active", "Moi"
    assert_select ".trophee", 0
  end
end
