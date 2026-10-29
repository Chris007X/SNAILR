# Page Points (29 octobre) : le barème des étapes, puis les étapes de la personne avec les points gagnés ou à gagner.
class PointsController < ApplicationController
  def show
    @bareme = Scoring.bareme
    @total = current_user.total_xp
    @palier_label = Scoring.tier_label(@total)
    @objectives = current_user.objectives.where(status: %w[in_progress completed]).includes(:top_steps).order(principal: :desc, created_at: :desc)
    @marques = current_user.mineur? ? [] : MarquePartenaire.all
  end
end
