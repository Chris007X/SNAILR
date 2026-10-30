# Un événement du plan de marquage (US06), horodaté en UTC, lié au visiteur anonyme.
class Event < ApplicationRecord
  belongs_to :user

  NAMES = %w[
    session_ouverte objectif_cree decoupage_recu etape_affichee etape_validee trop_gros
    vue_ensemble relance_choisie relance_envoyee email_laisse ressenti session_fermee
    objectif_principal_change objectif_recommande_choisi points_gagnes offre_vue partenaire_vu proposition_soumise proposition_votee
    pas_aujourdhui reparation_proposee quiz_repondu intention_saisie
    ordre_modifie reponse_envoyee reponse_aidee reponse_acceptee objectif_supprime objectif_partage
    bienvenue_terminee etape_commencee cadeau_debloque fiche_vue ressources_vues soutien_ferme
    compte_cree connexion apercu_vu intention_maintenant animation_rejouee
  ].freeze

  # Les seuls événements que le navigateur a le droit d'envoyer lui-même.
  CLIENT_NAMES = %w[session_fermee vue_ensemble ressenti objectif_partage etape_commencee apercu_vu intention_maintenant animation_rejouee].freeze

  validates :name, inclusion: { in: NAMES }

  # Une étape devient l'étape en cours (US20) : son numéro et son type.
  def self.track_step_shown(step)
    return if step.nil?

    track(step.objective.user, "etape_affichee",
          objectif_id: step.objective_id, numero: step.position, type: step.kind, sous_etape: step.sub?)
  end

  # Secondes écoulées depuis que l'étape est devenue l'étape en cours, si on le sait.
  def self.seconds_since_shown(step)
    shown = where(user_id: step.objective.user_id, name: "etape_affichee")
            .where("properties->>'objectif_id' = ? AND properties->>'numero' = ?", step.objective_id.to_s, step.position.to_s)
            .order(:created_at).last
    shown && (Time.current - shown.created_at).round
  end

  # La mesure ne doit jamais casser l'application : une erreur est journalisée, pas levée.
  def self.track(user, name, properties = {})
    create!(user: user, name: name, properties: properties)
  rescue StandardError => e
    Rails.logger.error("Event #{name} non enregistré : #{e.class} #{e.message}")
    nil
  end
end
