# Explorer (US15, enrichi le 29 octobre) : à la une, ce qui rapporte le plus, le catalogue par catégorie,
# Le volet « Partagés par d'autres personnes » a disparu le 29 octobre avec le bouton « Proposer dans Explorer ».
class ExplorerController < ApplicationController
  def show
    @categories = ObjectifRecommande.categories
    @objective = current_user.objectives.new

    @tendances = Objective.tendances
    # Mes étapes qui ont le plus rapporté : seulement les miennes. Une étape est un contenu privé,
    # même un défi partagé ne partage que son intitulé (US15), donc jamais celles des autres.
    @meilleures_etapes = Step.joins(:objective).where(objectives: { user_id: current_user.id }, done: true)
                             .where("xp_reward > 0").order(xp_reward: :desc).limit(40)
                             .map { |s| [s.title, s.xp_reward] }.uniq(&:first).first(5)

    # Les propositions acceptées par les votes rejoignent leur catégorie ; soumettre et voter se font dans Mes défis
    @acceptees = Proposition.acceptees.group_by(&:categorie)
    # Le badge partenaire de chaque catégorie (29 octobre), jamais pour une personne mineure (règle de l'US17)
    @partenaires = current_user.mineur? ? {} : @categories.to_h { |c| [c.slug, MarquePartenaire.pour_categorie(c.slug)] }
  end
end
