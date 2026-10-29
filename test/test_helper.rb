ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Add more helper methods to be used by all tests here...
  end
end

class ActionDispatch::IntegrationTest
  # L'entrée (29 octobre) : la promesse puis l'âge passent avant la première saisie.
  # Les tests qui regardent l'accueil d'une nouvelle personne la passent ici.
  def passer_bienvenue(majeur: false)
    post bienvenue_path, params: { majeur: majeur ? "1" : "0" }
  end
end
