class ObjectivesController < ApplicationController
  before_action :set_objective, only: %i[show toggle_share fermer_soutien destroy]

  # Supprimer un défi (demande du 29 octobre) : ses étapes et ses réponses partent avec lui, les événements restent
  def destroy
    title = @objective.title.truncate(40)
    @objective.destroy
    Event.track(current_user, "objectif_supprime", objectifs_restants: current_user.objectives.count)
    redirect_to objectives_path, notice: "« #{title} » est supprimé"
  end

  # « Partager mon défi, anonymement » (US15), jamais pour une personne mineure
  def toggle_share
    return redirect_to objectives_path, alert: "Le partage est réservé aux personnes de 18 ans ou plus (case dans Compte)" if current_user.mineur?

    @objective.update!(partage: !@objective.partage)
    redirect_to objectives_path, notice: @objective.partage ? "« #{@objective.title.truncate(40)} » est partagé, anonymement" : "« #{@objective.title.truncate(40)} » n'est plus partagé"
  end

  # La petite croix du soutien d'une marque, au-dessus de la spirale (30 octobre) : le bandeau ne revient plus sur ce défi.
  # Le cadeau reste dû à la fin, et la marque reste dans l'onglet des défis soutenus.
  def fermer_soutien
    unless @objective.soutien_ferme?
      @objective.update!(soutien_ferme: true)
      Event.track(current_user, "soutien_ferme", objectif_id: @objective.id, marque: MarquePartenaire.pour_defi(@objective.title)&.slug)
    end

    respond_to do |format|
      format.turbo_stream { render turbo_stream: turbo_stream.remove("spiral-soutien") }
      format.html { redirect_to objective_path(@objective) }
    end
  end

  before_action :bienvenue_first, only: [:home, :new]

  # Au retour (US05, Q1) : la spirale du défi principal s'il est ouvert,
  # sinon la saisie, avec « Défi terminé. Un autre ? » si le principal est fini.
  def home
    principal = current_user.principal_objective

    if principal&.open?
      redirect_to objective_path(principal)
    else
      @objective = current_user.objectives.new
      @principal_completed = principal&.completed?
      render :new
    end
  end

  # Un lien partagé (?objectif=…) ouvre l'accueil avec le défi déjà écrit
  def new
    @objective = current_user.objectives.new(title: params[:objectif].to_s.squish.first(Objective::TITLE_MAX_LENGTH).presence)
  end

  def create
    @objective = current_user.objectives.new(objective_params)

    if @objective.save
      @objective.make_principal!
      Event.track(current_user, "objectif_cree", objectif_id: @objective.id, longueur: @objective.title.length,
                                                 categorie: @objective.categorie)
      if @objective.categorie.present?
        Event.track(current_user, "objectif_recommande_choisi", objectif_id: @objective.id,
                                                                 categorie: @objective.categorie, source: params[:source].presence || "app")
      end
      # Un défi du catalogue est déjà découpé (29 octobre) : la spirale s'ouvre tout de suite, sans appel à l'IA
      if (etapes = CatalogueDecoupe.pour(@objective.title))
        @objective.poser_etapes!(etapes)
        Event.track(current_user, "decoupage_recu", objectif_id: @objective.id, delai_ms: 0, essais: 0, succes: true,
                                                     source: "catalogue", duree_etape1_min: etapes.first[:duration_min])
        Event.track_step_shown(@objective.current_step)
      else
        LlmResponseJob.perform_later(@objective.id)
      end
      redirect_to objective_path(@objective)
    else
      render :new, status: :unprocessable_entity
    end
  end

  # « Mes défis » (US13) : le principal en premier, puis du plus récent au plus ancien.
  def index
    # Les défis en cours seulement (29 octobre) : les terminés vivent dans Réalisations
    # Le principal en haut, puis l'ordre choisi (les défis jamais déplacés d'abord, du plus récent au plus ancien)
    @objectives = current_user.objectives.where.not(status: :completed)
                              .order(principal: :desc).order(Arel.sql("objectives.rang IS NOT NULL, objectives.rang, objectives.created_at DESC"))
                              .includes(:top_steps)
    @termines_count = current_user.objectives.completed.count
  end

  def show
    @steps = @objective.top_steps.sorted
    track_offres_vues
  end

  # Changement de principal en un clic (US13).
  # L'ordre de Mes défis (29 octobre), choisi par appui long et glisser : gardé, et le défi du haut devient le principal
  def ordonner
    ids = Array(params[:ids]).map(&:to_i)
    defis = current_user.objectives.where(id: ids).index_by(&:id)
    ordre = ids.filter_map { |id| defis[id] }
    Objective.transaction { ordre.each_with_index { |o, i| o.update_columns(rang: i + 1) } }

    premier = ordre.first
    if premier&.open? && !premier.principal?
      premier.make_principal!
      Event.track(current_user, "objectif_principal_change",
                  objectif_id: premier.id, objectifs_ouverts: current_user.objectives.open.count, par: "ordre")
    end
    head :no_content
  end

  private

  # L'entrée (29 octobre) : la première fois, la promesse et l'âge passent avant la saisie.
  # Sauf si la personne arrive par un lien partagé avec un défi déjà écrit, ou a déjà un défi.
  def bienvenue_first
    return if current_user.onboarded_at.present? || params[:objectif].present? || current_user.objectives.exists?

    redirect_to bienvenue_path
  end

  def set_objective
    @objective = current_user.objectives.find(params[:id])
  end

  # Une offre affichée sur la spirale est mesurée (US17), en version B seulement
  def track_offres_vues
    return unless current_user.variant_b?

    Offre.pour(@objective, current_user).each do |offre|
      Event.track(current_user, "offre_vue", offre_id: offre.id, objectif_id: @objective.id, seuil_points: offre.seuil_points)
    end
  end

  # La catégorie n'est gardée que si elle vient de la liste recommandée (US22)
  def objective_params
    permitted = params.expect(objective: [:title, :categorie])
    permitted[:categorie] = nil unless ObjectifRecommande.categorie(permitted[:categorie].to_s)
    permitted
  end
end
