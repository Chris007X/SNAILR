# La connexion (30 octobre) : sur un appareil où la personne avait commencé sans compte, ce qu'elle y a fait rejoint
# son compte (défis, étapes, points, historique), puis le visiteur anonyme est oublié.
class Users::SessionsController < Devise::SessionsController
  def create
    anonyme = visiteur_anonyme
    super do |user|
      user.rattacher!(anonyme) if anonyme
      cookies.delete(ApplicationController::ANONYMOUS_COOKIE)
      Event.track(user, "connexion", defis_rattaches: anonyme ? user.objectives.count : 0)
    end
  end

  protected

  def after_sign_in_path_for(user)
    stored_location_for(user) || objectives_path
  end

  def after_sign_out_path_for(_scope)
    accueil_path
  end

  private

  def visiteur_anonyme
    jeton = cookies.signed[ApplicationController::ANONYMOUS_COOKIE]
    User.find_by(anonymous_token: jeton) if jeton.present?
  end
end
