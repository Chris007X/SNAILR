# Une offre d'un partenaire (US17), débloquée par un seuil de points, donc par des étapes validées.
# Le moteur cherche dans ce catalogue selon la catégorie de l'objectif et les points ; il n'invente jamais une offre.
class Offre < ApplicationRecord
  validates :partenaire, :intitule, :texte, presence: true
  validates :seuil_points, numericality: { greater_than_or_equal_to: 0, only_integer: true }
  validates :categorie, inclusion: { in: ->(_) { ObjectifRecommande.categories.map(&:slug) } }, allow_nil: true

  scope :valides, ->(today = Date.current) {
    where("debut IS NULL OR debut <= ?", today).where("fin IS NULL OR fin >= ?", today)
  }

  # Les offres qu'une personne peut voir pour un objectif : accord donné, jamais mineure,
  # catégorie de l'objectif (ou offre toutes catégories), seuil de points atteint.
  def self.pour(objective, user, today: Date.current)
    return none unless user.offres_ok? && !user.mineur?

    valides(today)
      .where(categorie: [nil, objective.categorie].uniq)
      .where("seuil_points <= ?", user.total_xp)
      .order(:seuil_points, :partenaire)
  end
end
