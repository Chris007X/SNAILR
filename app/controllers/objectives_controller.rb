class ObjectivesController < ApplicationController
  before_action :set_objective, only: %i[show destroy]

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

  def index
    @objectives = current_user.objectives.order(created_at: :desc).includes(chat: :messages)
    @youtube_links = build_youtube_links(@objectives)
  end

  def show
    @steps = @objective.steps.sorted
  end

  def destroy
    @objective.destroy
    redirect_to objectives_path
  end

  private

  def set_objective
    @objective = current_user.objectives.find(params[:id])
  end

  def objective_params
    params.expect(objective: [:title])
  end

  def build_youtube_links(objectives)
    objectives.each_with_object({}) do |objective, hash|
      next unless objective.chat

      last_msg = objective.chat.messages.select { |m| m.role == "assistant" }.last
      next unless last_msg

      urls = last_msg.content.scan(%r{https?://(?:www\.)?youtube\.com/watch\?v=[\w-]+})
      hash[objective.id] = urls if urls.any?
    end
  end
end
