# Écran Compte : interrupteur A ou B (US12) et déclaration de minorité.
class AccountsController < ApplicationController
  def show
  end

  def update
    if current_user.update(account_params)
      redirect_to compte_path, notice: "Réglages enregistrés"
    else
      render :show, status: :unprocessable_entity
    end
  end

  private

  def account_params
    permitted = params.expect(user: [:variante, :mineur, :offres_ok])
    # Jamais d'offres pour une personne mineure (US17)
    permitted[:offres_ok] = false if permitted[:mineur] == "1" || current_user.mineur?
    permitted
  end
end
