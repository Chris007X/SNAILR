# Intention d'implémentation (US21, Gollwitzer) : « où et quand ferez-vous la suivante ? »
# Deux champs facultatifs, mais au moins un rempli pour qu'il y ait une intention.
class Intention < ApplicationRecord
  belongs_to :step

  normalizes :place, with: ->(place) { place.squish.presence }

  validate :place_or_time

  private

  def place_or_time
    errors.add(:base, "Indiquez un lieu ou un moment") if place.blank? && at.blank?
  end
end
