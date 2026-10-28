class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  # :validatable est remplacé par les validations conditionnelles ci-dessous,
  # car un visiteur anonyme n'a ni e-mail ni mot de passe.
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable

  has_many :objectives, dependent: :destroy
  has_one :principal_objective, -> { principal }, class_name: "Objective"
  has_many :chats, dependent: :destroy
  has_many :events, dependent: :destroy

  validates :email, presence: true, uniqueness: { case_sensitive: false },
                    format: { with: Devise.email_regexp }, unless: :anonymous?
  validates :password, presence: true, confirmation: true,
                       length: { in: Devise.password_length }, if: :password_required?
  validates :display_name, presence: true, unless: :anonymous?
  validates :total_xp, numericality: { greater_than_or_equal_to: 0 }

  def anonymous?
    anonymous_token.present?
  end

  protected

  def password_required?
    !anonymous? && (!persisted? || !password.nil? || !password_confirmation.nil?)
  end
end
