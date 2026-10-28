# Ordre des étapes (US23) : seules les étapes non faites se déplacent, les faites restent figées (F05).
# L'étape placée en tête devient l'étape en cours ; au-delà de 30 minutes, on propose « Trop gros ».
class OrdersController < ApplicationController
  before_action :set_objective

  def show
    @steps = @objective.top_steps.sorted
    @current = @objective.current_step
    @too_long = @current && @current.duration_min.to_i > ObjectiveSplitter::FIRST_STEP_MAX_MINUTES
  end

  def update
    step = @objective.top_steps.find(params[:step_id])
    direction = params[:direction] == "up" ? -1 : 1

    if step.done
      return redirect_to ordre_objective_path(@objective), alert: "Une étape faite ne bouge plus"
    end

    movable = @objective.top_steps.where(done: false).sorted.to_a
    index = movable.index(step)
    neighbour = movable[index + direction] if index && (index + direction).between?(0, movable.size - 1)

    if neighbour
      Step.transaction do
        a, b = step.position, neighbour.position
        step.update!(position: b)
        neighbour.update!(position: a)
      end
      Event.track(current_user, "ordre_modifie", objectif_id: @objective.id, numero: step.position,
                                                  sens: direction.negative? ? "monter" : "descendre")
      Event.track_step_shown(@objective.current_step) if @objective.current_step != step && [step, neighbour].include?(@objective.current_step)
    end

    redirect_to ordre_objective_path(@objective)
  end

  private

  def set_objective
    @objective = current_user.objectives.find(params[:id])
  end
end
