class Objective < ApplicationRecord
  belongs_to :user
  has_many :steps, dependent: :destroy
  has_one :chat, dependent: :destroy

  enum :status, {
    in_creation: "in_creation",
    in_progress: "in_progress",
    completed: "completed",
    failed: "failed"
  }

  TITLE_MAX_LENGTH = 200

  normalizes :title, with: ->(title) { title.squish }

  validates :title, presence: { message: "Écrivez votre objectif en une phrase" },
                    length: { maximum: TITLE_MAX_LENGTH, message: "#{TITLE_MAX_LENGTH} caractères au plus" }
  validates :progress, numericality: { in: 0..100 }

  def current_step
    steps.where(done: false).order(:position).first
  end

  # Progression en étapes faites sur étapes totales, jamais pondérée par des points (D5).
  def refresh_progress!
    total = steps.count
    done_count = steps.done.count
    attributes = { progress: total.positive? ? (done_count * 100.0 / total).round : 0 }
    attributes[:status] = :completed if total.positive? && done_count == total
    update!(attributes)
  end
end
