# Ce que la personne écrit dans une étape (US24, étendu le 29 octobre à toute étape) : une réponse, ou le compte rendu
# de ce qui a été fait, avec parfois un lien. Jamais effacée. Quand elle est acceptée, elle porte le mot de l'app et une piste.
class Reponse < ApplicationRecord
  belongs_to :step

  VERDICTS = %w[aidee acceptee].freeze
  MAX_PER_STEP = 3
  MAX_LENGTH = 500

  validates :verdict, inclusion: { in: VERDICTS }
  validate :contenus_within_limits

  scope :acceptees, -> { where(verdict: "acceptee") }

  def acceptee? = verdict == "acceptee"

  def lien_label
    lien_titre.presence || lien
  end

  # « 2 min 07 » quand la page a dit sa durée (une vidéo)
  def lien_duree_label
    return nil unless lien_duree.to_i.positive?

    m, sec = lien_duree.to_i.divmod(60)
    m.positive? ? "#{m} min #{format('%02d', sec)}" : "#{sec} s"
  end

  private

  def contenus_within_limits
    errors.add(:contenus, "doit être une liste") unless contenus.is_a?(Array)
    return unless contenus.is_a?(Array)

    errors.add(:contenus, "#{MAX_LENGTH} caractères par champ au plus") if contenus.any? { |c| c.to_s.length > MAX_LENGTH }
    errors.add(:contenus, "ne peut pas être vide") if lien.blank? && contenus.all? { |c| c.to_s.strip.empty? }
  end
end
