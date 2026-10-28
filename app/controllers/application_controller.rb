class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Pas de compte obligatoire : chaque visiteur reçoit un identifiant anonyme à sa première visite.
  before_action :ensure_visitor, unless: :devise_controller?
  before_action :configure_permitted_parameters, if: :devise_controller?

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  ANONYMOUS_COOKIE = :snailr_uid

  # Devise renvoie le compte connecté ; sinon le visiteur anonyme lié au cookie signé.
  def current_user
    super || anonymous_user
  end

  # Vrai seulement pour un compte avec e-mail, pas pour un visiteur anonyme.
  def user_signed_in?
    !current_user.anonymous?
  end

  protected

  def ensure_visitor
    current_user
  end

  def anonymous_user
    @anonymous_user ||= find_anonymous_user || create_anonymous_user
  end

  def find_anonymous_user
    token = cookies.signed[ANONYMOUS_COOKIE]
    User.find_by(anonymous_token: token) if token.present?
  end

  def create_anonymous_user
    user = User.create!(anonymous_token: SecureRandom.uuid)
    cookies.permanent.signed[ANONYMOUS_COOKIE] = { value: user.anonymous_token, httponly: true, same_site: :lax }
    user
  end

  def configure_permitted_parameters
    # For additional fields in app/views/devise/registrations/new.html.erb
    devise_parameter_sanitizer.permit(:sign_up, keys: [:first_name, :last_name, :display_name])

    # For additional in app/views/devise/registrations/edit.html.erb
    devise_parameter_sanitizer.permit(:account_update, keys: [:first_name, :last_name, :display_name])
  end
end
