# Explorer (US15, enrichi le 29 octobre) : à la une, les défis soutenus, le catalogue par catégorie.
# Pas de monnaie affichée (modèle défis soutenus) : les points restent une mesure interne.
class ExplorerController < ApplicationController
  def show
    @categories = ObjectifRecommande.categories
    @objective = current_user.objectives.new
    @tendances = Objective.tendances
    # Les propositions acceptées par les votes rejoignent leur catégorie ; celles en attente se votent ici (29 octobre),
    # proposer se fait depuis Mes défis
    @acceptees = Proposition.acceptees.group_by(&:categorie)
    @propositions = Proposition.en_vote.limit(20)
    @votees = current_user.persisted? ? PropositionVote.where(user: current_user).pluck(:proposition_id).to_set : Set.new
    # Les défis soutenus par une marque (minorité choisie du catalogue), jamais pour une personne mineure (règle de l'US17)
    @defis_soutenus = current_user.mineur? ? [] : MarquePartenaire.defis_soutenus
    @soutiens = @defis_soutenus.to_h { |titre, m| [ObjectifRecommande.normalize(titre), m] }
  end
end
