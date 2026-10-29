# Autocomplétion de la barre de recherche de l'accueil (US22) : catégories et objectifs recommandés.
class RecherchesController < ApplicationController
  skip_before_action :track_session

  def index
    result = ObjectifRecommande.search(params[:q], categorie: params[:categorie].presence)
    # Le soutien d'une marque (29 octobre, modèle défis soutenus), seulement sur les défis soutenus, jamais pour une personne mineure.
    # Pour le tri (30 octobre) : la durée totale du défi.
    objectifs = result[:objectifs].map do |o|
      { texte: o.texte, categorie: o.categorie, categorie_nom: o.categorie_nom, source: "app",
        partenaire: (current_user.mineur? ? nil : partenaire_json(o.texte)),
        duree_min: duree(o.texte) }
    end

    # Les objectifs partagés par d'autres (US15), sur l'accueil comme sur Explorer
    q = ObjectifRecommande.normalize(params[:q])
    Objective.shared_titles(except_user: current_user).each do |title, categorie|
      next if params[:categorie].present? && categorie != params[:categorie]
      next unless q.blank? || ObjectifRecommande.normalize(title).include?(q)
      next if objectifs.any? { |o| o[:texte].casecmp?(title) }

      objectifs << { texte: title, categorie: categorie, categorie_nom: "Partagé par quelqu'un", source: "utilisateurs", duree_min: nil }
    end

    render json: {
      categories: result[:categories].map { |c| { slug: c.slug, nom: c.nom } },
      objectifs: objectifs
    }
  end

  private

  # Le temps des cinq étapes d'un défi du catalogue pré-découpé, en minutes (leur somme) ; inconnu sinon.
  # Ce n'est pas le temps d'atteindre le but (on ne parle pas espagnol en 1 h 15) : l'écran l'affiche « 5 étapes · 1 h 15 »
  def duree(title)
    CatalogueDecoupe.pour(title)&.sum { |e| e[:duration_min].to_i }
  end

  def partenaire_json(title)
    resume = MarquePartenaire.resume(title)
    resume && resume.merge(url: partenaire_path(resume[:slug]))
  end
end
