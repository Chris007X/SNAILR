# Liens en un geste des e-mails de relance (US07, US19) : « C'est fait », « Trop gros », ouvrir, se désinscrire.
# Le jeton identifie le visiteur et remet son cookie sur cet appareil.
class RelanceLinksController < ApplicationController
  skip_before_action :ensure_visitor
  skip_before_action :track_session
  before_action :set_user_from_token

  def open
    recognize_visitor

    case params[:action_name]
    when "fait"
      step = @user.principal_objective&.current_step
      if step
        step.complete!
        Event.track(@user, "etape_validee", objectif_id: step.objective_id, numero: step.position, type: step.kind, depuis: "relance")
        step.objective.refresh_progress!
        Event.track_step_shown(step.objective.current_step)
      end
      redirect_to root_path, notice: step ? "Étape #{step.position} faite. Rien d'autre à faire aujourd'hui." : nil
    when "trop_gros"
      redirect_to root_path, notice: "Touchez « Trop gros » pour la couper en deux"
    when "stop"
      @user.update!(relance_active: false)
      render :stopped
    else
      redirect_to root_path
    end
  end

  private

  def set_user_from_token
    @user = User.find_by(relance_token: params[:token])
    head :not_found unless @user
  end

  # Un visiteur anonyme retrouve son chemin sur cet appareil ; un compte se connecte (US09)
  def recognize_visitor
    return unless @user.anonymous?

    cookies.permanent.signed[ANONYMOUS_COOKIE] = { value: @user.anonymous_token, httponly: true, same_site: :lax }
    @anonymous_user = @user
  end
end
