# Page Réalisations (US25, F36) : tout ce qui est fait, jamais ce qui reste.
# Sans monnaie affichée (29 octobre, modèle défis soutenus) : le palier nommé, les étapes faites, les défis terminés.
class RealisationsController < ApplicationController
  def show
    objectives = current_user.objectives.includes(:steps).order(principal: :desc, created_at: :desc)
    @termines, @en_cours = objectives.partition(&:completed?)
    @en_cours = @en_cours.reject(&:failed?)
    @etapes_faites = Step.joins(:objective).where(objectives: { user_id: current_user.id }, done: true).count
    @palier_label = current_user.variant_b? ? Scoring.tier_label(current_user.total_xp) : nil
    # Volet « Trophées » (29 octobre) : un trophée par défi terminé, avec son parcours ; le Palmarès n'existe plus
    @trophees = params[:vue] == "trophees"
  end
end
