# Explorer (US15) : la recherche et les catégories de l'accueil, plus les objectifs partagés par d'autres.
class ExplorerController < ApplicationController
  def show
    @categories = ObjectifRecommande.categories
    @shared = Objective.shared_titles(except_user: current_user)
    @objective = current_user.objectives.new
  end
end
