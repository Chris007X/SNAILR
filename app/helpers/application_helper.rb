module ApplicationHelper
  # Typologie des étapes (US20, partie 17.4 du dossier)
  KIND_LABELS = {
    "action" => "Action",
    "defi" => "Défi minuté",
    "lecture" => "Lecture courte",
    "quiz" => "Quiz",
    "preuve" => "Preuve",
    "pause" => "Pause",
    "reponse" => "Réponse"
  }.freeze

  def kind_label(kind)
    KIND_LABELS[kind.to_s]
  end

  # « Action · 15 min », ou « Pause » seule quand il n'y a pas de durée
  def step_meta(step)
    [kind_label(step.kind), (step.duration_min.to_i.positive? ? "#{step.duration_min} min" : nil)].compact.join(" · ")
  end

  DAYS = %w[dimanche lundi mardi mercredi jeudi vendredi samedi].freeze
  MONTHS = %w[janvier février mars avril mai juin juillet août septembre octobre novembre décembre].freeze

  # « le mardi à 10 h » (US07)
  def relance_slot_label(user)
    return "" unless user.relance_jour && user.relance_heure

    "le #{User::DAY_NAMES[user.relance_jour]} à #{user.relance_heure} h"
  end

  # « samedi 1er novembre »
  def day_label(time)
    time = time.in_time_zone
    day = time.day == 1 ? "1er" : time.day.to_s
    "#{DAYS[time.wday]} #{day} #{MONTHS[time.month - 1]}"
  end

  # « samedi 1er novembre à 10 h », sans jamais parler de retard (US18)
  def slot_label(time)
    time = time.in_time_zone
    hour = time.min.zero? ? "#{time.hour} h" : "#{time.hour} h #{format('%02d', time.min)}"
    "#{day_label(time)} à #{hour}"
  end
end
