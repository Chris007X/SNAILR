# Décide qui relancer et envoie (US07, règles de la partie 17.7 du dossier) :
# au créneau hebdomadaire choisi, une fois par semaine au plus ; au créneau posé sur l'étape
# (« Pas aujourd'hui », intention) ; jamais deux relances sur la même étape sans une action entre les deux.
# Après dix jours sans session, mode reprise (US19).
module RelanceScheduler
  WEEK_GAP = 6.days
  ACTIONS = %w[etape_validee trop_gros pas_aujourdhui intention_saisie].freeze
  REPRISE_AFTER = 10.days

  def self.run(now = Time.current)
    sent = 0
    User.where(relance_active: true).where.not(email: [nil, ""]).find_each do |user|
      step = step_for(user)
      next unless step && due?(user, step, now) && !already_sent_without_action?(user, step)

      reprise = reprise?(user, now)
      deliver(user, step, now, reprise: reprise)
      sent += 1
    end
    sent
  end

  def self.step_for(user)
    objective = user.principal_objective
    objective&.open? ? objective.current_step : nil
  end

  def self.due?(user, step, now)
    now = now.in_time_zone
    weekly = user.relance_jour == now.wday && user.relance_heure == now.hour &&
             (user.last_relance_at.nil? || user.last_relance_at <= now - WEEK_GAP)
    posed = step.postponed_until.present? && step.postponed_until.between?(now.beginning_of_hour, now.end_of_hour)
    weekly || posed
  end

  # Une action depuis la dernière relance : valider, couper, repousser, poser une intention
  def self.already_sent_without_action?(user, step)
    return false if user.last_relance_step_id != step.id || user.last_relance_at.nil?

    !user.events.where(name: ACTIONS).where("created_at > ?", user.last_relance_at).exists?
  end

  def self.reprise?(user, now)
    last_session = user.events.where(name: "session_ouverte").maximum(:created_at)
    last_session.present? && last_session <= now - REPRISE_AFTER
  end

  def self.deliver(user, step, now, reprise: false)
    RelanceMailer.prochaine_etape(user, step, reprise: reprise).deliver_now
    user.update!(last_relance_at: now, last_relance_step_id: step.id)
    Event.track(user, "relance_envoyee", canal: "email", objectif_id: step.objective_id, numero: step.position, reprise: reprise)
    Event.track(user, "reparation_proposee", canal: "email", jours_depuis_session: days_since_session(user, now), mode_reprise: reprise)
  end

  def self.days_since_session(user, now)
    last_session = user.events.where(name: "session_ouverte").maximum(:created_at)
    last_session ? ((now - last_session) / 1.day).floor : nil
  end
end
