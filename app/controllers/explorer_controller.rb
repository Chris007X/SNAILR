# Explorer (US15, enrichi le 29 octobre) : à la une, les défis soutenus, le catalogue par catégorie.
# Pas de monnaie affichée (modèle défis soutenus) : les points restent une mesure interne.
class ExplorerController < ApplicationController
  def show
    @categories = ObjectifRecommande.categories
    @objective = current_user.objectives.new
    @tendances = Objective.tendances
    # Les défis soutenus par une marque (minorité choisie du catalogue), jamais pour une personne mineure (règle de l'US17)
    @defis_soutenus = current_user.mineur? ? [] : MarquePartenaire.defis_soutenus
    @soutiens = @defis_soutenus.to_h { |titre, m| [ObjectifRecommande.normalize(titre), m] }
  end
end
