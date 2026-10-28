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
end
