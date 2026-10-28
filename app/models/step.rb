class Step < ApplicationRecord
  belongs_to :objective

  validates :done, inclusion: { in: [false, true] }
  validates :position, numericality: { greater_than_or_equal_to: 1 }
  validates :kind, inclusion: { in: ObjectiveSplitter::KINDS }, allow_nil: true
  validates :duration_min, numericality: { greater_than_or_equal_to: 0, only_integer: true }, allow_nil: true

  scope :done, -> { where(done: true) }
  scope :sorted, -> { order(:position) }

  def mark_step_as_done
    self.done = true
  end
end
