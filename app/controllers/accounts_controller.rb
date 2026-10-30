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
    permitted = params.expect(user: [:majeur, :offres_ok, :theme_ui, :nouvelles_ok])
    # L'accord pour les nouvelles est daté quand il est donné (30 octobre), effacé quand il est retiré
    if permitted.key?(:nouvelles_ok)
      oui = permitted[:nouvelles_ok] == "1"
      permitted[:nouvelles_ok_at] = oui ? (current_user.nouvelles_ok_at || Time.current) : nil
    end
    # Jamais d'offres pour une personne mineure (US17)
    permitted[:offres_ok] = false unless permitted.fetch(:majeur, current_user.majeur? ? "1" : "0") == "1"
    permitted
  end
end
