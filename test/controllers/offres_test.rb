require "test_helper"

# Offres partenaires (US17) : mécanisme seul, catalogue vide en production
class OffresTest < ActionDispatch::IntegrationTest
  setup do
    get root_path
    @user = User.last
    @user.update!(majeur: true)
    @objective = @user.objectives.create!(title: "Reprendre le sport en douceur", status: :in_progress, categorie: "bouger")
    @objective.make_principal!
    @objective.steps.create!(position: 1, title: "Marcher dix minutes")

    Offre.create!(partenaire: "Club du coin", intitule: "Une séance d'essai", categorie: "bouger", seuil_points: 20, texte: "Offerte sur présentation de ce message.")
    Offre.create!(partenaire: "Librairie", intitule: "Un marque-page", categorie: nil, seuil_points: 0, texte: "Pour tout objectif.")
    Offre.create!(partenaire: "Conservatoire", intitule: "Un cours de piano", categorie: "apprendre", seuil_points: 0, texte: "Autre catégorie.")
    Offre.create!(partenaire: "Expirée", intitule: "Trop tard", categorie: nil, seuil_points: 0, texte: "Finie.", fin: 1.day.ago.to_date)
  end

  test "le moteur cherche dans le catalogue par catégorie et seuil de points, avec accord, jamais pour un mineur" do
    assert_empty Offre.pour(@objective, @user), "sans accord, rien"

    @user.update!(offres_ok: true, total_xp: 10)
    assert_equal ["Librairie"], Offre.pour(@objective, @user).map(&:partenaire), "seuil 20 pas atteint, autre catégorie exclue, expirée exclue"

    @user.update!(total_xp: 40)
    assert_equal ["Librairie", "Club du coin"], Offre.pour(@objective, @user).map(&:partenaire)

    @user.update!(majeur: false)
    assert_empty Offre.pour(@objective, @user)
  end

  test "l'accord se donne dans Compte, jamais pour une personne mineure" do
    get compte_path
    assert_select "input[name='user[offres_ok]'][type=checkbox]"

    patch compte_path, params: { user: { variante: "B", majeur: "1", offres_ok: "1" } }
    assert @user.reload.offres_ok

    patch compte_path, params: { user: { variante: "B", majeur: "0", offres_ok: "1" } }
    assert_not @user.reload.offres_ok, "décocher 18 ans ou plus retire l'accord"
    get compte_path
    assert_select "input[name='user[offres_ok]']", 0
  end

  test "les offres n'apparaissent qu'en version B, sous le score, et chaque affichage est mesuré" do
    @user.update!(offres_ok: true, total_xp: 40, variante: "A")
    get objective_path(@objective)
    assert_select ".offres", 0, "rien en version A"
    assert_nil Event.find_by(name: "offre_vue")

    @user.update!(variante: "B")
    get objective_path(@objective)
    assert_select ".offres .offre", 2
    assert_select ".offres .list-title", "Club du coin · Une séance d'essai"
    assert_equal 2, Event.where(name: "offre_vue").count
    assert_equal 20, Event.where(name: "offre_vue").order(:created_at).last.properties["seuil_points"]

    Offre.delete_all
    get objective_path(@objective)
    assert_select ".offres", 0, "catalogue vide : rien, et rien d'inventé"
  end
end
