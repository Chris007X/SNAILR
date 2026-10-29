require "test_helper"

# Catégories et objectifs recommandés (US22)
class ObjectifRecommandeTest < ActiveSupport::TestCase
  test "six catégories et douze objectifs chacune, chaque objectif tient en une phrase" do
    assert_equal 6, ObjectifRecommande.categories.size
    assert_equal 72, ObjectifRecommande.objectifs.size
    ObjectifRecommande.categories.each { |c| assert_equal 12, c.objectifs.size, c.nom }
    ObjectifRecommande.objectifs.each { |o| assert o.texte.length <= Objective::TITLE_MAX_LENGTH }
  end

  test "la recherche ignore les accents et la casse, sur les catégories et les objectifs" do
    result = ObjectifRecommande.search("CREER")
    assert_equal ["Créer"], result[:categories].map(&:nom)
    assert_includes result[:objectifs].map(&:texte), "Tenir un carnet de dessin"

    result = ObjectifRecommande.search("piano")
    assert_empty result[:categories]
    assert_equal ["Apprendre le piano"], result[:objectifs].map(&:texte)

    assert_empty ObjectifRecommande.search("xyzzy")[:objectifs]
  end

  test "une catégorie limite la recherche à ses objectifs" do
    result = ObjectifRecommande.search("", categorie: "bouger")
    assert_empty result[:categories]
    assert_equal 12, result[:objectifs].size
    assert result[:objectifs].all? { |o| o.categorie == "bouger" }
  end
end
