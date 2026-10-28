# Une réponse envoyée à une étape de type « réponse » (US24). Jamais effacée.
class Reponse < ApplicationRecord
  belongs_to :step

  VERDICTS = %w[aidee acceptee].freeze
  MAX_PER_STEP = 3
  MAX_LENGTH = 500

  validates :verdict, inclusion: { in: VERDICTS }
  validate :contenus_within_limits

  scope :acceptees, -> { where(verdict: "acceptee") }

  private

  def contenus_within_limits
    errors.add(:contenus, "doit être une liste") unless contenus.is_a?(Array)
    return unless contenus.is_a?(Array)

    errors.add(:contenus, "#{MAX_LENGTH} caractères par champ au plus") if contenus.any? { |c| c.to_s.length > MAX_LENGTH }
    errors.add(:contenus, "ne peut pas être vide") if contenus.all? { |c| c.to_s.strip.empty? }
  end
end
