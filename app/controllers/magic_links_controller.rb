# Compte léger par e-mail (US09) : laisser son e-mail après la première étape faite,
# et recevoir un lien magique pour retrouver son chemin ailleurs.
class MagicLinksController < ApplicationController
  # Depuis la spirale : enregistre l'e-mail du visiteur et envoie le lien
  def create
    email = params[:email].to_s.strip
    return render json: { error: "Indiquez un e-mail" }, status: :unprocessable_entity if email.blank?

    had_email = current_user.email.present?
    current_user.email = email
    return render json: { error: "Cet e-mail ne semble pas valide" }, status: :unprocessable_entity unless current_user.save

    Event.track(current_user, "email_laisse") unless had_email
    MagicLinkMailer.retrouver(current_user).deliver_later
    render json: { ok: true, message: "C'est noté. Un lien pour retrouver votre chemin part vers #{email}." }
  end

  # Depuis l'écran Relance, sur un autre appareil : « j'ai déjà un chemin, envoyez-moi mon lien »
  def request_link
    email = params[:email].to_s.strip
    user = User.where("lower(email) = ?", email.downcase).order(:created_at).last if email.present?
    MagicLinkMailer.retrouver(user).deliver_later if user

    # Même réponse qu'un e-mail existe ou non : rien n'est révélé
    redirect_to relance_path, notice: "Si un chemin existe pour #{email}, son lien vient de partir"
  end
end
