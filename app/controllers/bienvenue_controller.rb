# L'entrée (29 octobre) : deux écrans avant la saisie. 1. La promesse. 2. Une question, l'âge. Puis l'accueil.
# La version avec points (B) devient la version par défaut ; une personne mineure reste servie en A (US12).
class BienvenueController < ApplicationController
  def show
    @etape = params[:etape] == "2" ? 2 : 1
    @spirale = helpers.loading_spiral
  end

  def create
    majeur = params[:majeur] == "1"
    current_user.update!(majeur: majeur, variante: "B", onboarded_at: Time.current)
    Event.track(current_user, "bienvenue_terminee", majeur: majeur)
    redirect_to accueil_path
  end
end
