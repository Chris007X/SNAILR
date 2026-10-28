module ApplicationHelper
  DAYS = %w[dimanche lundi mardi mercredi jeudi vendredi samedi].freeze
  MONTHS = %w[janvier février mars avril mai juin juillet août septembre octobre novembre décembre].freeze

  # « samedi 1er novembre à 10 h », sans jamais parler de retard (US18)
  def slot_label(time)
    time = time.in_time_zone
    day = time.day == 1 ? "1er" : time.day.to_s
    hour = time.min.zero? ? "#{time.hour} h" : "#{time.hour} h #{format('%02d', time.min)}"
    "#{DAYS[time.wday]} #{day} #{MONTHS[time.month - 1]} à #{hour}"
  end
end
