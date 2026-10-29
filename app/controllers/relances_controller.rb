# Relance (US07) : e-mail, jour et heure choisis, une relance par semaine au plus. Le réglage vit dans Compte (29 octobre).
class RelancesController < ApplicationController
  def show
    redirect_to compte_path(anchor: "relance")
  end

  def update
    had_email = current_user.email.present?
    current_user.assign_attributes(relance_params.merge(relance_active: true))

    if current_user.email.blank?
      current_user.errors.add(:email, "Indiquez un e-mail pour recevoir la relance")
      return render "accounts/show", status: :unprocessable_entity
    end

    if current_user.save
      current_user.relance_token!
      Event.track(current_user, "email_laisse") if !had_email
      Event.track(current_user, "relance_choisie", jour: current_user.relance_jour, heure: current_user.relance_heure)
      redirect_to compte_path(anchor: "relance"), notice: "Relance enregistrée : #{helpers.relance_slot_label(current_user)}"
    else
      render "accounts/show", status: :unprocessable_entity
    end
  end

  # Désinscription en un clic depuis l'écran
  def destroy
    current_user.update!(relance_active: false)
    redirect_to compte_path(anchor: "relance"), notice: "Vous ne recevrez plus de relance"
  end

  private

  def relance_params
    params.expect(user: [:email, :relance_jour, :relance_heure])
  end
end
