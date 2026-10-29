# L'ancienne page Points (29 octobre) vit désormais dans Réalisations.
class PointsController < ApplicationController
  def show
    redirect_to realisations_path(anchor: "bareme")
  end
end
