# Les marques partenaires exemple (29 octobre, modèle défis soutenus) : chacune soutient quelques défis du catalogue,
# son cadeau ou sa promotion se débloque quand la personne termine l'un d'eux. Jamais pour une personne mineure (US17).
class PartenairesController < ApplicationController
  def index
    @marques = current_user.mineur? ? [] : MarquePartenaire.all
    @etats = @marques.to_h { |m| [m.slug, m.etats_pour(current_user)] }
    @debloquees = @marques.select { |m| m.debloquee_par?(current_user) }.map(&:slug).to_set
  end

  def show
    @marque = MarquePartenaire.find(params[:slug])
    raise ActionController::RoutingError, "Marque inconnue" unless @marque

    if current_user.mineur?
      redirect_to accueil_path, notice: "Les défis soutenus par une marque sont réservés aux personnes majeures. Vous pouvez le préciser dans Compte." and return
    end

    @etats = @marque.etats_pour(current_user)
    @debloquee = @marque.debloquee_par?(current_user)
    Event.track(current_user, "partenaire_vu", marque: @marque.slug, debloquee: @debloquee)
  end
end
