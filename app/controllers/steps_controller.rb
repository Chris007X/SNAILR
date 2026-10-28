class StepsController < ApplicationController
  # « C'est fait » (US04) : seule l'étape en cours se valide, et jamais dans l'autre sens.
  # En version B, l'étape validée rapporte des points (US16).
  def mark_step_as_done
    step = Step.find(params[:id])
    objective = step.objective
    return head :forbidden unless objective.user == current_user

    unless step.done || step.current?
      return render json: { error: "Seule l'étape en cours peut être validée" }, status: :unprocessable_entity
    end

    score = nil
    unless step.done
      step.complete!
      Event.track(current_user, "etape_validee", objectif_id: objective.id, numero: step.position)
      score = Scoring.award!(current_user, step) if current_user.variant_b?
    end
    objective.refresh_progress!
    next_step = objective.current_step

    render json: {
      done_count: objective.steps.done.count,
      total_count: objective.steps.count,
      progress: objective.progress,
      next_step_id: next_step&.id,
      completed: objective.completed?,
      score: score
    }
  end
end
