class Step < ApplicationRecord
  belongs_to :objective

  validates :done, inclusion: { in: [false, true] }
  validates :position, numericality: { greater_than_or_equal_to: 1 }
  validates :kind, inclusion: { in: ObjectiveSplitter::KINDS }, allow_nil: true
  validates :duration_min, numericality: { greater_than_or_equal_to: 0, only_integer: true }, allow_nil: true
  validate :never_undone

  scope :done, -> { where(done: true) }
  scope :sorted, -> { order(:position) }

  # L'étape en cours est la première non faite. Seule elle peut être validée (US04).
  def current?
    !done && objective.current_step == self
  end

  def complete!
    return if done

    update!(done: true, done_at: Time.current)
  end

  private

  # Jamais de recul : une étape faite reste faite (F05).
  def never_undone
    errors.add(:done, "ne peut pas être annulée") if done_was && !done
    errors.add(:done_at, "ne peut pas être effacée") if done_at_was.present? && done_at.nil?
  end
end
