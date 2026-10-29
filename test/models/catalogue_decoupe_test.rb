require "test_helper"

# Le catalogue pré-découpé (29 octobre) : chaque défi du catalogue a ses cinq étapes prêtes, aux règles du découpeur
class CatalogueDecoupeTest < ActiveSupport::TestCase
  setup { CatalogueDecoupe.reload! } # ici, le vrai fichier

  test "tous les défis du catalogue sont pré-découpés, avec cinq étapes valides" do
    skip "config/catalogue_decoupe.yml pas encore produit (bin/rails catalogue:predecouper)" unless CatalogueDecoupe.count.positive?

    manquants = ObjectifRecommande.objectifs.map(&:texte).reject { |t| CatalogueDecoupe.pour(t) }
    assert_empty manquants, "défis sans découpage"

    ObjectifRecommande.objectifs.each do |o|
      steps = CatalogueDecoupe.pour(o.texte)
      assert_equal 5, steps.size, o.texte
      assert_nil ObjectiveSplitter.valider(steps), "#{o.texte} : #{ObjectiveSplitter.valider(steps)}"
    end
  end

  test "la clé ignore accents et casse, et un défi inconnu rend nil" do
    assert_nil CatalogueDecoupe.pour("Un défi que personne n'a écrit")
    skip unless CatalogueDecoupe.count.positive?
    assert_equal CatalogueDecoupe.pour("Apprendre le piano"), CatalogueDecoupe.pour("  apprendre LE PIANO ")
  end
end
