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

  protected

  def password_required?
    !anonymous? && (!persisted? || !password.nil? || !password_confirmation.nil?)
  end
end
