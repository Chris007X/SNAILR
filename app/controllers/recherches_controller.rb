# Autocomplétion de la barre de recherche de l'accueil (US22) : catégories et objectifs recommandés.
class RecherchesController < ApplicationController
  skip_before_action :track_session

  def index
    result = ObjectifRecommande.search(params[:q], categorie: params[:categorie].presence)

    render json: {
      categories: result[:categories].map { |c| { slug: c.slug, nom: c.nom } },
      objectifs: result[:objectifs].map { |o| { texte: o.texte, categorie: o.categorie, categorie_nom: o.categorie_nom } }
    }
  end
end
