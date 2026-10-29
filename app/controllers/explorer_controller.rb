# Explorer (US15, enrichi le 29 octobre) : à la une, ce qui rapporte le plus, le catalogue par catégorie,
# et les objectifs partagés.
class ExplorerController < ApplicationController
  def show
    @categories = ObjectifRecommande.categories
    @shared = Objective.shared_titles(except_user: current_user)
    @objective = current_user.objectives.new

    @tendances = Objective.tendances
    # Les étapes qui ont le plus rapporté, toutes personnes confondues, par intitulé
    @meilleures_etapes = Step.where(done: true).where("xp_reward > 0").order(xp_reward: :desc).limit(40)
                             .map { |s| [s.title, s.xp_reward] }.uniq(&:first).first(5)

    # Les propositions acceptées par les votes rejoignent leur catégorie ; soumettre et voter se font dans Mes défis
    @acceptees = Proposition.acceptees.group_by(&:categorie)
    # Le badge partenaire de chaque catégorie (29 octobre), jamais pour une personne mineure (règle de l'US17)
    @partenaires = current_user.mineur? ? {} : @categories.to_h { |c| [c.slug, MarquePartenaire.pour_categorie(c.slug)] }
  end
end
