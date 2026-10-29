# Page Réalisations (US25, F36) : tout ce qui est fait, jamais ce qui reste.
# Depuis le 29 octobre, elle porte aussi les points : total, palier, barème et points gagnés par étape.
class RealisationsController < ApplicationController
  def show
    objectives = current_user.objectives.includes(:steps).order(principal: :desc, created_at: :desc)
    @termines, @en_cours = objectives.partition(&:completed?)
    @en_cours = @en_cours.reject(&:failed?)
    @total = current_user.total_xp
    @palier_label = Scoring.tier_label(@total)
    @bareme = Scoring.bareme
    # Volet « Palmarès » : les objectifs, jamais les personnes
    @palmares = Objective.palmares if params[:vue] == "palmares"
  end
end
