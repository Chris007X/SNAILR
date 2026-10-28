class ObjectivesController < ApplicationController
  before_action :set_objective, only: %i[show make_principal]

  # Au retour (US05, Q1) : la spirale de l'objectif principal s'il est ouvert,
  # sinon la saisie, avec « Objectif terminé. Un autre ? » si le principal est fini.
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

  def new
    @objective = current_user.objectives.new
  end

  def create
    @objective = current_user.objectives.new(objective_params)

    if @objective.save
      @objective.make_principal!
      Event.track(current_user, "objectif_cree", objectif_id: @objective.id, longueur: @objective.title.length)
      LlmResponseJob.perform_later(@objective.id)
      redirect_to objective_path(@objective)
    else
      render :new, status: :unprocessable_entity
    end
  end

  # « Mes objectifs » (US13) : le principal en premier, puis du plus récent au plus ancien.
  def index
    @objectives = current_user.objectives.order(principal: :desc, created_at: :desc).includes(:top_steps)
    @open_count = current_user.objectives.open.count
  end

  def show
    @steps = @objective.top_steps.sorted
  end

  # Changement de principal en un clic (US13).
  def make_principal
    @objective.make_principal!
    Event.track(current_user, "objectif_principal_change",
                objectif_id: @objective.id, objectifs_ouverts: current_user.objectives.open.count)
    redirect_to objectives_path, notice: "« #{@objective.title.truncate(40)} » est votre objectif principal"
  end

  private

  def set_objective
    @objective = current_user.objectives.find(params[:id])
  end

  def objective_params
    params.expect(objective: [:title])
  end
end
