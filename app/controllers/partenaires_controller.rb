# Page d'une marque partenaire exemple (29 octobre) : la marque, sa promotion ou son cadeau, les points requis.
class PartenairesController < ApplicationController
  # L'onglet Partenaires (29 octobre) : toutes les marques, leurs offres et les points requis
  def index
    @points = current_user.total_xp
    @marques = current_user.mineur? ? [] : MarquePartenaire.all
  end

  def show
    @marque = MarquePartenaire.find(params[:slug])
    raise ActionController::RoutingError, "Marque inconnue" unless @marque

    # Jamais d'offre pour une personne mineure (règle de l'US17)
    if current_user.mineur?
      redirect_to accueil_path, notice: "Les offres des partenaires sont réservées aux personnes majeures. Vous pouvez le préciser dans Compte." and return
    end

    @points = current_user.total_xp
    @manque = [@marque.points - @points, 0].max
    Event.track(current_user, "partenaire_vu", marque: @marque.slug, points_requis: @marque.points, points: @points)
  end
end
