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
    params.expect(user: [:variante, :mineur])
  end
end
