# Explorer (US15, enrichi le 29 octobre) : à la une, ce qui rapporte le plus, le catalogue par catégorie,
# les objectifs partagés, et les propositions soumises au vote.
class ExplorerController < ApplicationController
  def show
    @categories = ObjectifRecommande.categories
    @shared = Objective.shared_titles(except_user: current_user)
    @objective = current_user.objectives.new

    @tendances = Objective.tendances
    # Les étapes qui ont le plus rapporté, toutes personnes confondues, par intitulé
    @meilleures_etapes = Step.where(done: true).where("xp_reward > 0").order(xp_reward: :desc).limit(40)
                             .map { |s| [s.title, s.xp_reward] }.uniq(&:first).first(5)

    @propositions = Proposition.en_vote.includes(:user).limit(20)
    @acceptees = Proposition.acceptees.group_by(&:categorie)
    @votees = current_user.persisted? ? PropositionVote.where(user: current_user).pluck(:proposition_id).to_set : Set.new
    @proposition = Proposition.new(kind: "defi")
  end
end
