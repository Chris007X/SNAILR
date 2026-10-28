class Step < ApplicationRecord
  belongs_to :objective
  has_one :intention, dependent: :destroy

  validates :done, inclusion: { in: [false, true] }
  validates :position, numericality: { greater_than_or_equal_to: 1 }
  validates :kind, inclusion: { in: ObjectiveSplitter::KINDS }, allow_nil: true
  validates :duration_min, numericality: { greater_than_or_equal_to: 0, only_integer: true }, allow_nil: true
  validate :never_undone

  scope :done, -> { where(done: true) }
  scope :sorted, -> { order(:position) }

  # L'étape en cours est la première non faite. Seule elle peut être validée (US04).
  def current?
    !done && objective.current_step == self
  end

  def complete!
    return if done

    update!(done: true, done_at: Time.current)
  end

  # « Pas aujourd'hui » (US18) : trois créneaux, aucun compteur, la progression ne bouge pas.
  SLOTS = %w[demain_soir samedi_matin je_choisis].freeze

  def self.slot_time(slot, chosen = nil, now: Time.current)
    case slot
    when "demain_soir" then now.tomorrow.change(hour: 19, min: 0)
    when "samedi_matin" then (now.to_date + ((6 - now.wday) % 7).then { |d| d.zero? ? 7 : d }).in_time_zone.change(hour: 10, min: 0)
    when "je_choisis" then chosen.present? ? Time.zone.parse(chosen.to_s) : nil
    end
  end

  def postpone!(slot, chosen = nil)
    at = Step.slot_time(slot, chosen)
    raise ArgumentError, "créneau invalide" if at.nil? || at <= Time.current

    update!(postponed_until: at)
    at
  end

  def postponed?
    postponed_until.present? && postponed_until > Time.current
  end

  # Enregistre l'intention ; le moment saisi devient le créneau de relance de l'étape (US21).
  def record_intention!(place:, at:)
    moment = at.present? ? Time.zone.parse(at.to_s) : nil
    raise ArgumentError, "moment passé" if moment && moment <= Time.current

    transaction do
      intention&.destroy
      created = create_intention!(place: place, at: moment)
      update!(postponed_until: moment) if moment
      created
    end
  end

  private

  # Jamais de recul : une étape faite reste faite (F05).
  def never_undone
    errors.add(:done, "ne peut pas être annulée") if done_was && !done
    errors.add(:done_at, "ne peut pas être effacée") if done_at_was.present? && done_at.nil?
  end
end
