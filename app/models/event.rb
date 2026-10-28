# Un événement du plan de marquage (US06), horodaté en UTC, lié au visiteur anonyme.
class Event < ApplicationRecord
  belongs_to :user

  NAMES = %w[
    session_ouverte objectif_cree decoupage_recu etape_affichee etape_validee trop_gros
    vue_ensemble relance_choisie relance_envoyee email_laisse ressenti session_fermee
    objectif_principal_change objectif_recommande_choisi points_gagnes offre_vue
    pas_aujourdhui reparation_proposee quiz_repondu intention_saisie
  ].freeze

  # Les seuls événements que le navigateur a le droit d'envoyer lui-même.
  CLIENT_NAMES = %w[session_fermee vue_ensemble ressenti].freeze

  validates :name, inclusion: { in: NAMES }

  # La mesure ne doit jamais casser l'application : une erreur est journalisée, pas levée.
  def self.track(user, name, properties = {})
    create!(user: user, name: name, properties: properties)
  rescue StandardError => e
    Rails.logger.error("Event #{name} non enregistré : #{e.class} #{e.message}")
    nil
  end
end
