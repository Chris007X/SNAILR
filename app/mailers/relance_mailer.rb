# E-mail de relance (US07), en texte brut, sous 10 Ko (partie 10.3 du dossier).
# Modèle unique (US19) : l'acte, la durée, la porte de réparation. Jamais « retard », « abandon », « série ».
class RelanceMailer < ApplicationMailer
  def prochaine_etape(user, step, reprise: false)
    @user = user
    @step = step
    @reprise = reprise
    @token = user.relance_token!

    subject = reprise ? "Une étape de cinq minutes vous attend" : "Votre étape #{step.position} vous attend"
    mail(to: user.email, subject: subject)
  end
end
