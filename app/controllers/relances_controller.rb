# Écran Relance (US07) : e-mail, jour et heure choisis, une relance par semaine au plus.
class RelancesController < ApplicationController
  def show
  end

  def update
    had_email = current_user.email.present?
    current_user.assign_attributes(relance_params.merge(relance_active: true))

    if current_user.email.blank?
      current_user.errors.add(:email, "Indiquez un e-mail pour recevoir la relance")
      return render :show, status: :unprocessable_entity
    end

    if current_user.save
      current_user.relance_token!
      Event.track(current_user, "email_laisse") if !had_email
      Event.track(current_user, "relance_choisie", jour: current_user.relance_jour, heure: current_user.relance_heure)
      redirect_to relance_path, notice: "Relance enregistrée : #{helpers.relance_slot_label(current_user)}"
    else
      render :show, status: :unprocessable_entity
    end
  end

  # Désinscription en un clic depuis l'écran
  def destroy
    current_user.update!(relance_active: false)
    redirect_to relance_path, notice: "Vous ne recevrez plus de relance"
  end

  private

  def relance_params
    params.expect(user: [:email, :relance_jour, :relance_heure])
  end
end
