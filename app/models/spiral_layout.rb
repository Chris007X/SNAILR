# Place les étapes dans les cinq carrés de Fibonacci (5, 3, 2, 1, 1) de la spirale (US03).
# Le plus grand carré porte l'étape en cours, les suivants les étapes à venir dans l'ordre,
# puis les étapes faites, de la plus récente à la plus ancienne.
class SpiralLayout
  Slot = Struct.new(:size, :area)

  # Grille de 5 colonnes sur 8 lignes, dans l'ordre de la spirale vers le centre.
  SLOTS = [
    Slot.new(5, "1 / 1 / 6 / 6"),
    Slot.new(3, "6 / 1 / 9 / 4"),
    Slot.new(2, "7 / 4 / 9 / 6"),
    Slot.new(1, "6 / 5 / 7 / 6"),
    Slot.new(1, "6 / 4 / 7 / 5")
  ].freeze

  # Tracé de la courbe dans une viewBox de 5 sur 8, un quart de cercle par carré.
  CURVE = "M 5 0 A 5 5 0 0 0 0 5 A 3 3 0 0 0 3 8 A 2 2 0 0 0 5 6 A 1 1 0 0 0 4 5 A 1 1 0 0 0 3 6".freeze

  def initialize(steps)
    @steps = steps.sort_by(&:position)
  end

  def current
    @steps.find { |step| !step.done }
  end

  def ordered
    upcoming = @steps.reject(&:done)
    done = @steps.select(&:done).reverse
    upcoming + done
  end

  # Paires [étape, carré], du plus grand carré au plus petit.
  def placements
    ordered.zip(SLOTS).reject { |_, slot| slot.nil? }
  end

  def state_of(step)
    return "faite" if step.done
    step == current ? "en cours" : "à venir"
  end
end
