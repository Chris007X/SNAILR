# Page Réalisations (US25, F36) : tout ce qui est fait, jamais ce qui reste.
class RealisationsController < ApplicationController
  def show
    objectives = current_user.objectives.includes(:steps).order(principal: :desc, created_at: :desc)
    @termines, @en_cours = objectives.partition(&:completed?)
    @en_cours = @en_cours.reject(&:failed?)
  end
end
