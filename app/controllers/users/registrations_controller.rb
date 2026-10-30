# L'inscription (30 octobre) : le visiteur anonyme devient un compte, le même enregistrement, avec ses défis, ses étapes,
# ses points et son historique. Prénom, e-mail, mot de passe ; l'accord pour les nouvelles par e-mail est facultatif.
class Users::RegistrationsController < Devise::RegistrationsController
  def new
    return redirect_to(compte_path, notice: "Vous avez déjà un compte.") unless current_user.anonymous?

    @source = params[:depuis].presence
    self.resource = current_user
  end

  def create
    visiteur = current_user
    return redirect_to(compte_path) unless visiteur.anonymous?

    champs = params.expect(user: [:first_name, :email, :password, :nouvelles_ok])
    @source = params[:depuis].presence
    nouvelles = champs[:nouvelles_ok] == "1"

    if visiteur.inscrire(prenom: champs[:first_name], email: champs[:email], password: champs[:password],
                         nouvelles_ok: nouvelles, source: @source)
      cookies.delete(ApplicationController::ANONYMOUS_COOKIE)
      sign_in(:user, visiteur)
      Event.track(visiteur, "compte_cree", depuis: @source, defis: visiteur.objectives.count, nouvelles: nouvelles)
      redirect_to after_sign_up_path_for(visiteur), notice: "Bienvenue #{visiteur.first_name} ! Votre compte est créé, votre chemin est gardé."
    else
      self.resource = visiteur
      render :new, status: :unprocessable_entity
    end
  end

  protected

  def after_sign_up_path_for(_user)
    stored_location_for(:user) || objectives_path
  end
end
