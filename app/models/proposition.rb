# Un défi ou une étape proposé par une personne (29 octobre) : il entre dans Explorer quand assez de gens votent pour.
# Soumettre est réservé aux personnes majeures (comme le partage, US15) ; voter est ouvert à tous, une voix par personne.
class Proposition < ApplicationRecord
  SEUIL = 10
  KINDS = %w[defi etape].freeze
  KIND_LABELS = { "defi" => "Défi", "etape" => "Étape" }.freeze

  belongs_to :user

  normalizes :title, with: ->(title) { Objective.capitaliser(title) }
  has_many :votes, class_name: "PropositionVote", dependent: :destroy

  validates :title, presence: true, length: { minimum: 3, maximum: Objective::TITLE_MAX_LENGTH }
  validates :kind, inclusion: { in: KINDS }
  validates :status, inclusion: { in: %w[en_vote acceptee] }
  validates :categorie, inclusion: { in: ->(_) { ObjectifRecommande.categories.map(&:slug) } }, allow_blank: true

  scope :en_vote, -> { where(status: "en_vote").order(votes_count: :desc, created_at: :desc) }
  scope :acceptees, -> { where(status: "acceptee").order(:title) }

  def acceptee?
    status == "acceptee"
  end

  def kind_label
    KIND_LABELS[kind]
  end

  def categorie_nom
    ObjectifRecommande.categorie(categorie)&.nom
  end

  def manque
    [SEUIL - votes_count, 0].max
  end

  # Une voix par personne : un second vote la retire. Au seuil, la proposition est acceptée et le reste.
  def vote_by!(user)
    transaction do
      vote = votes.find_by(user: user)
      if vote
        vote.destroy!
        update!(votes_count: votes.count)
      else
        votes.create!(user: user)
        update!(votes_count: votes.count, status: (votes.count >= SEUIL ? "acceptee" : status))
      end
    end
    reload
  end
end
