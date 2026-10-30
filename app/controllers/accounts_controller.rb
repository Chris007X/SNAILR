# Écran Compte : interrupteur A ou B (US12) et déclaration de minorité.
class AccountsController < ApplicationController
  def show
  end

  def update
    if current_user.update(account_params)
      redirect_to compte_path, notice: current_user.majeur? ? "Réglages enregistrés : points et offres actifs" : "Réglages enregistrés"
    else
      render :show, status: :unprocessable_entity
    end
  end

  private

  def account_params
    # La variante ne se règle plus ici (29 octobre) : B par défaut, A pour une personne mineure ; ?version= reste pour les essais
    permitted = params.expect(user: [:majeur, :offres_ok, :theme_ui])
    # Jamais d'offres pour une personne mineure (US17)
    permitted[:offres_ok] = false unless permitted.fetch(:majeur, current_user.majeur? ? "1" : "0") == "1"
    permitted
  end
end
