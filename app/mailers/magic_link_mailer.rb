# Lien magique (US09) : retrouver son chemin sur un autre appareil, sans mot de passe.
class MagicLinkMailer < ApplicationMailer
  def retrouver(user)
    @user = user
    @token = user.relance_token!
    mail(to: user.email, subject: "Votre lien pour retrouver votre chemin")
  end
end
