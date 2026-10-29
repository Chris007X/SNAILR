class PropositionVote < ApplicationRecord
  belongs_to :proposition
  belongs_to :user
  validates :user_id, uniqueness: { scope: :proposition_id }
end
