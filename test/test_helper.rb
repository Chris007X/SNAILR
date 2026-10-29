ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Le catalogue pré-découpé (29 octobre) ne s'applique pas aux tests, sauf à ceux qui le demandent
    setup { CatalogueDecoupe.desactiver! }
    # Le bilan d'un défi terminé (29 octobre) s'écrit sans le modèle dans les tests, sauf ceux qui en donnent un faux
    setup { BilanRedacteur.desactiver! }
    setup { FicheRedacteur.desactiver! }
    # Jamais de recherche web dans les tests, sauf ceux qui donnent un faux modèle
    setup { RessourcesWeb.desactiver! }
  end
end

class ActionDispatch::IntegrationTest
  # L'entrée (29 octobre) : la promesse puis l'âge passent avant la première saisie.
  # Les tests qui regardent l'accueil d'une nouvelle personne la passent ici.
  def passer_bienvenue(majeur: false)
    post bienvenue_path, params: { majeur: majeur ? "1" : "0" }
  end
end
