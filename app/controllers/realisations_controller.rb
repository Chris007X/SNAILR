# Page Réalisations (US25, F36 ; refaite le 29 octobre) : les défis terminés, et ce que chaque étape a rapporté.
# Les défis en cours sont dans Mes défis. Points et paliers en version B : ils font monter les paliers, ils ne s'échangent pas.
class RealisationsController < ApplicationController
  def show
    @termines = current_user.objectives.completed.includes(:top_steps).sort_by { |o| -(o.termine_at || o.updated_at).to_i }
    @etapes_faites = Step.joins(:objective).where(objectives: { user_id: current_user.id }, done: true).count
    @en_cours = current_user.objectives.open.count
    @score = current_user.variant_b? ? Scoring.tableau(current_user) : nil
  end
end
