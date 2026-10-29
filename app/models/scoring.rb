# Points, paliers et badges de la version B (US16, règles de la partie 17.3 du dossier).
# Les points ne tombent que sur une étape validée, jamais sur une intention, et le total ne descend jamais.
# Depuis le 29 octobre, ils se voient de nouveau, étape par étape : ils font monter les paliers et ne s'échangent pas
# (les cadeaux viennent des défis soutenus). Chaque étape garde ce qu'elle a rapporté.
module Scoring
  # Barème croissant avec le numéro de l'étape : 10, 20, 30, 40, 50. Doublé sur l'objectif principal.
  POINTS_PER_POSITION = 10
  STEPS_COUNT = 5
  # À partir de cette étape, la validation demande une preuve (photo, réponse ou fichier) : page Points, 29 octobre.
  PROOF_FROM_POSITION = 3

  # Paliers nommés, du seuil de points au nom. Les mots décrivent le mouvement, jamais la personne.
  # Dix paliers (29 octobre) : un défi principal vaut 300 points, il en faut une dizaine pour les monter tous.
  TIERS = [
    [0, "au départ"],
    [10, "premier pas"],
    [60, "en route"],
    [150, "ça tient"],
    [300, "lancé"],
    [500, "sur la durée"],
    [800, "loin du départ"],
    [1200, "au long cours"],
    [1800, "grand voyage"],
    [2500, "tour complet"]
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

  def self.points_for(step, principal: step.objective.principal?)
    base = POINTS_PER_POSITION * step.position
    base /= 2 if step.sub?
    principal ? base * 2 : base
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

  # Le palier suivant : son nom, ce qu'il reste, et l'avancée depuis le palier atteint (pour une jauge). nil au dernier.
  def self.prochain(total)
    i = tier_for(total)
    seuil, nom = TIERS[i + 1]
    return nil unless seuil

    base = TIERS[i].first
    { nom: nom, reste: seuil - total, progress: ((total - base) * 100.0 / (seuil - base)).round }
  end

  # Une récompense gardée sur une étape, en mots
  def self.recompense_label(recompense)
    nom = recompense["nom"].to_s
    case recompense["type"]
    when "badge" then "Badge : #{nom.downcase}"
    when "palier" then "Palier #{recompense["numero"]} atteint : #{nom}"
    when "trophee" then nom
    when "cadeau" then "Cadeau #{nom} débloqué"
    else nom
    end
  end

  RECOMPENSE_ICONES = { "badge" => "🏅", "palier" => "⛰️", "trophee" => "🏆", "cadeau" => "🎁" }.freeze

  # Le tableau de la page Réalisations : total, palier, palier suivant, badges gagnés
  def self.tableau(user)
    recompenses = Step.joins(:objective).where(objectives: { user_id: user.id }, done: true).pluck(:recompenses).flatten
    { total: user.total_xp, palier_label: tier_label(user.total_xp), prochain: prochain(user.total_xp),
      badges: recompenses.count { |r| r.is_a?(Hash) && r["type"] == "badge" } }
  end

  # Attribue les points d'une étape qui vient d'être validée, garde sur l'étape ce qu'elle a rapporté
  # (un badge à la 1re, 3e et 5e étape d'un défi, un palier franchi) et renvoie l'état du score.
  def self.award!(user, step, track: true)
    value = points_for(step)
    done_count = step.objective.top_steps.done.count
    avant = user.total_xp
    apres = avant + value
    badge = step.sub? ? nil : BADGES[done_count]
    recompenses = []
    recompenses << { "type" => "badge", "nom" => badge } if badge
    if tier_for(apres) > tier_for(avant)
      recompenses << { "type" => "palier", "numero" => tier_for(apres), "nom" => TIERS[tier_for(apres)].last }
    end

    User.transaction do
      step.update!(xp_reward: value, recompenses: recompenses)
      user.update!(total_xp: apres)
    end

    if track
      Event.track(user, "points_gagnes",
                  points: value, total: user.total_xp,
                  objectif_id: step.objective_id, objectif_principal: step.objective.principal?)
    end

    summary(user, done_count).merge(gagnes: value, badge: badge, prochain: prochain(apres),
                                    recompenses: recompenses.map { |r| "#{RECOMPENSE_ICONES[r["type"]]} #{recompense_label(r)}" })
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
