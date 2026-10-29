# Proposer un défi (29 octobre), depuis Mes défis ; voter, depuis Explorer. Une voix par personne.
class PropositionsController < ApplicationController
  def create
    if current_user.mineur?
      return redirect_to objectives_path(anchor: "soumettre"), alert: "Soumettre un défi est réservé aux personnes de 18 ans ou plus (case dans Compte)"
    end

    proposition = current_user.propositions.new(proposition_params)
    if proposition.save
      proposition.vote_by!(current_user)
      Event.track(current_user, "proposition_soumise", proposition_id: proposition.id, kind: proposition.kind, categorie: proposition.categorie)
      redirect_to objectives_path(anchor: "soumettre"), notice: "Proposé : « #{proposition.title.truncate(40)} ». À #{Proposition::SEUIL} votes dans Explorer, il entre dans le catalogue."
    else
      redirect_to objectives_path(anchor: "soumettre"), alert: proposition.errors.full_messages.first
    end
  end

  def vote
    proposition = Proposition.find(params[:id])
    proposition.vote_by!(current_user)
    Event.track(current_user, "proposition_votee", proposition_id: proposition.id, votes: proposition.votes_count, acceptee: proposition.acceptee?)
    notice = proposition.acceptee? ? "« #{proposition.title.truncate(40)} » entre dans le catalogue." : nil
    redirect_to explorer_path(anchor: (proposition.acceptee? ? "explorer-#{proposition.categorie || "propositions"}" : "proposition-#{proposition.id}")), notice: notice
  end

  private

  def proposition_params
    params.expect(proposition: [:title, :categorie, :kind])
  end
end
