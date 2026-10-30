class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  # :validatable est remplacé par les validations conditionnelles ci-dessous,
  # car un visiteur anonyme n'a ni e-mail ni mot de passe.
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable

  has_many :propositions, dependent: :destroy
  has_many :objectives, dependent: :destroy
  has_one :principal_objective, -> { principal }, class_name: "Objective"
  has_many :chats, dependent: :destroy
  has_many :events, dependent: :destroy

  validates :email, presence: true, uniqueness: { case_sensitive: false },
                    format: { with: Devise.email_regexp }, unless: :anonymous?
  # Un visiteur anonyme peut laisser un e-mail pour la relance (US07), sans compte
  validates :email, format: { with: Devise.email_regexp }, allow_blank: true, if: :anonymous?
  validates :relance_jour, inclusion: { in: 0..6 }, allow_nil: true
  validates :relance_heure, inclusion: { in: 0..23 }, allow_nil: true

  before_create { self.relance_token ||= SecureRandom.urlsafe_base64(24) }

  DAY_NAMES = %w[dimanche lundi mardi mercredi jeudi vendredi samedi].freeze

  def relance_token!
    update!(relance_token: SecureRandom.urlsafe_base64(24)) if relance_token.blank?
    relance_token
  end

  # Relance prête : active, avec un e-mail et un créneau
  def relance_ready?
    relance_active? && email.present? && relance_jour.present? && relance_heure.present?
  end
  validates :password, presence: true, confirmation: true,
                       length: { in: Devise.password_length }, if: :password_required?
  validates :display_name, presence: true, unless: :anonymous?
  validates :total_xp, numericality: { greater_than_or_equal_to: 0 }
  validates :variante, inclusion: { in: VARIANTS = %w[A B].freeze }
  # Le thème d'interface (30 octobre) : « nuit » (fond noir mat, texte blanc), par défaut, ou « clair », choisi dans Compte
  THEMES_UI = %w[clair nuit].freeze
  validates :theme_ui, inclusion: { in: THEMES_UI }, allow_nil: true

  def anonymous?
    anonymous_token.present?
  end

  # Sans la case « J'ai 18 ans ou plus » cochée dans Compte, la personne est traitée comme mineure.
  def mineur?
    !majeur?
  end

  # La version réellement servie : jamais B pour une personne mineure (US12).
  def variant
    mineur? ? "A" : variante
  end

  def variant_b?
    variant == "B"
  end

  # Le thème servi : le mode nuit tant que la personne n'a pas choisi le thème clair (30 octobre, nuit par défaut)
  def theme
    theme_ui.presence || "nuit"
  end

  def theme_nuit?
    theme == "nuit"
  end

  # L'inscription (30 octobre) : le visiteur anonyme devient un compte, le même enregistrement, avec tout son chemin
  def inscrire(prenom:, email:, password:, nouvelles_ok: false, source: nil)
    jeton = anonymous_token
    assign_attributes(first_name: prenom.to_s.strip, display_name: prenom.to_s.strip, email: email.to_s.strip.downcase,
                      password: password, anonymous_token: nil, inscrit_at: Time.current, source_inscription: source.presence,
                      nouvelles_ok: nouvelles_ok, nouvelles_ok_at: (nouvelles_ok ? Time.current : nil))
    return true if save

    self.anonymous_token = jeton # l'inscription a échoué : la personne reste le visiteur qu'elle était
    false
  end

  # Connexion sur un appareil où la personne avait commencé sans compte : ses défis et son historique rejoignent le compte.
  # Un seul défi principal par personne : celui du compte reste principal s'il en a un.
  def rattacher!(anonyme)
    return if anonyme.nil? || anonyme == self || !anonyme.anonymous?

    transaction do
      anonyme.objectives.update_all(principal: false) if objectives.principal.exists?
      anonyme.objectives.update_all(user_id: id)
      anonyme.events.update_all(user_id: id)
      update!(total_xp: total_xp.to_i + anonyme.total_xp.to_i, majeur: majeur? || anonyme.majeur?,
              theme_ui: theme_ui || anonyme.theme_ui, onboarded_at: onboarded_at || anonyme.onboarded_at)
    end
  end

  protected

  def password_required?
    !anonymous? && (!persisted? || !password.nil? || !password_confirmation.nil?)
  end
end
