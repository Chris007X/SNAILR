# Autocomplétion de la barre de recherche de l'accueil (US22) : catégories et objectifs recommandés.
class RecherchesController < ApplicationController
  skip_before_action :track_session

  def index
    result = ObjectifRecommande.search(params[:q], categorie: params[:categorie].presence)
    objectifs = result[:objectifs].map { |o| { texte: o.texte, categorie: o.categorie, categorie_nom: o.categorie_nom, source: "app" } }

    # Les objectifs partagés par d'autres (US15), sur l'accueil comme sur Explorer
    q = ObjectifRecommande.normalize(params[:q])
    Objective.shared_titles(except_user: current_user).each do |title, categorie|
      next if params[:categorie].present? && categorie != params[:categorie]
      next unless q.blank? || ObjectifRecommande.normalize(title).include?(q)
      next if objectifs.any? { |o| o[:texte].casecmp?(title) }

      objectifs << { texte: title, categorie: categorie, categorie_nom: "Partagé par quelqu'un", source: "utilisateurs" }
    end

    render json: {
      categories: result[:categories].map { |c| { slug: c.slug, nom: c.nom } },
      objectifs: objectifs
    }
  end
end
