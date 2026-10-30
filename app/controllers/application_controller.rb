class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Pas de compte obligatoire : chaque visiteur reçoit un identifiant anonyme à sa première visite.
  before_action :ensure_visitor, unless: :devise_controller?
  before_action :apply_variant_param, unless: :devise_controller?
  before_action :apply_theme_ui, unless: :devise_controller?
  before_action :track_session, unless: :devise_controller?
  before_action :configure_permitted_parameters, if: :devise_controller?

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  helper_method :tracking_session, :current_variant, :theme_nuit?

  ANONYMOUS_COOKIE = :snailr_uid
  SESSION_GAP = 30.minutes

  # Variante A ou B du test (US12), lue une fois par requête.
  def current_variant
    current_user.variant
  end

  def tracking_session
    { id: session[:snailr_session_id], started_at: session[:snailr_session_started_at] }
  end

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

  # Bascule manuelle de vendredi : ?version=B ou ?version=A dans l'adresse (US12).
  def apply_variant_param
    wanted = params[:version].to_s.upcase
    return unless User::VARIANTS.include?(wanted) && wanted != current_user.variante

    current_user.update(variante: wanted)
  end

  # Le mode nuit (30 octobre) : par défaut, le thème clair se choisit dans Compte ; « ?theme=nuit » ou « ?theme=clair » dans l'adresse
  # le règle aussi, pour tester ou présenter.
  def apply_theme_ui
    voulu = params[:theme].to_s.downcase
    current_user.update_column(:theme_ui, voulu) if User::THEMES_UI.include?(voulu) && voulu != current_user.theme_ui
  end

  def theme_nuit?
    current_user&.theme_nuit? || false
  end

  # Une session s'ouvre à la première requête, ou après 30 minutes sans activité (US06).
  def track_session
    last_seen = session[:snailr_last_seen_at]
    now = Time.current.to_i

    if last_seen.nil? || Time.at(last_seen) < SESSION_GAP.ago
      session[:snailr_session_id] = SecureRandom.hex(8)
      session[:snailr_session_started_at] = now
      Event.track(current_user, "session_ouverte", session_id: session[:snailr_session_id], variante: current_variant, theme: current_user.theme)
    end

    session[:snailr_last_seen_at] = now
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
