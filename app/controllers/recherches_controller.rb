# Autocomplétion de la barre de recherche de l'accueil (US22) : catégories et objectifs recommandés.
class RecherchesController < ApplicationController
  skip_before_action :track_session

  def index
    result = ObjectifRecommande.search(params[:q], categorie: params[:categorie].presence)
    # La marque partenaire de la catégorie (29 octobre), jamais pour une personne mineure (règle de l'US17)
    partenaires = current_user.mineur? ? {} : ObjectifRecommande.categories.to_h { |c| [c.slug, partenaire_json(c.slug)] }
    objectifs = result[:objectifs].map do |o|
      { texte: o.texte, categorie: o.categorie, categorie_nom: o.categorie_nom, source: "app", partenaire: partenaires[o.categorie] }
    end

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

  private

  def partenaire_json(categorie_slug)
    resume = MarquePartenaire.resume(categorie_slug)
    resume && resume.merge(url: partenaire_path(resume[:slug]))
  end
end
