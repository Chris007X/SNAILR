# Points, paliers et badges de la version B (US16, règles de la partie 17.3 du dossier).
# Les points ne tombent que sur une étape validée, jamais sur une intention,
# et le total ne descend jamais.
module Scoring
  # Barème croissant avec le numéro de l'étape : 10, 20, 30, 40, 50. Doublé sur l'objectif principal.
  POINTS_PER_POSITION = 10
  STEPS_COUNT = 5
  # À partir de cette étape, la validation demande une preuve (photo, réponse ou fichier) : page Points, 29 octobre.
  PROOF_FROM_POSITION = 3

  # Paliers nommés, du seuil de points au nom. Les mots décrivent le mouvement, jamais la personne.
  TIERS = [
    [0, "au départ"],
    [10, "premier pas"],
    [60, "en route"],
    [120, "ça tient"],
    [200, "lancé"],
    [300, "arrivé"]
  ].freeze

  # Badges en texte, selon le nombre d'étapes faites sur l'objectif.
  BADGES = {
    1 => "Première étape faite",
    3 => "Trois étapes faites",
    5 => "Cinq étapes faites"
  }.freeze

  # Une sous-étape (US11) rapporte la moitié d'une étape de la spirale.
  # Le barème affiché sur la page Points : une ligne par étape de la spirale
  Ligne = Struct.new(:position, :points, :points_principal, :duree, :preuve, keyword_init: true)
  DUREES = ["moins de 30 minutes", "30 minutes à 1 heure", "environ 1 heure", "1 à 2 heures", "2 heures ou plus"].freeze

  def self.bareme
    (1..STEPS_COUNT).map do |position|
      Ligne.new(position: position, points: POINTS_PER_POSITION * position, points_principal: POINTS_PER_POSITION * position * 2,
                duree: DUREES[position - 1], preuve: position >= PROOF_FROM_POSITION)
    end
  end

  # Ce qu'un objectif entier rapporte : 10 + 20 + … + 50, doublé s'il est principal
  def self.points_objectif(principal: false)
    total = (1..STEPS_COUNT).sum { |i| POINTS_PER_POSITION * i }
    principal ? total * 2 : total
  end

  def self.preuve_requise?(step)
    !step.sub? && step.position >= PROOF_FROM_POSITION
  end

  def self.points_for(step)
    base = POINTS_PER_POSITION * step.position
    base /= 2 if step.sub?
    step.objective.principal? ? base * 2 : base
  end

  def self.tier_for(total)
    TIERS.rindex { |threshold, _| total >= threshold } || 0
  end

  def self.tier_label(total)
    tier = tier_for(total)
    name = TIERS[tier].last
    tier.zero? ? name.capitalize : "Palier #{tier} : #{name}"
  end

  def self.badges_for(done_count)
    BADGES.select { |needed, _| done_count >= needed }.values
  end

  def self.points_label(total)
    "#{total} point#{"s" if total > 1}"
  end

  # Attribue les points d'une étape qui vient d'être validée et renvoie l'état du score.
  def self.award!(user, step)
    value = points_for(step)
    done_count = step.objective.top_steps.done.count

    User.transaction do
      step.update!(xp_reward: value)
      user.update!(total_xp: user.total_xp + value)
    end

    Event.track(user, "points_gagnes",
                points: value, total: user.total_xp,
                objectif_id: step.objective_id, objectif_principal: step.objective.principal?)

    summary(user, done_count).merge(gagnes: value, badge: BADGES[done_count])
  end

  def self.summary(user, done_count)
    {
      total: user.total_xp,
      palier: tier_for(user.total_xp),
      palier_label: tier_label(user.total_xp),
      points_label: points_label(user.total_xp),
      badges: badges_for(done_count)
    }
  end
end
