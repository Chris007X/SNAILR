class Objective < ApplicationRecord
  belongs_to :user
  has_many :steps, dependent: :destroy
  # Les étapes de la spirale, sans les sous-étapes (US11)
  has_many :top_steps, -> { where(parent_id: nil) }, class_name: "Step"
  has_one :chat, dependent: :destroy

  enum :status, {
    in_creation: "in_creation",
    in_progress: "in_progress",
    completed: "completed",
    failed: "failed"
  }

  TITLE_MAX_LENGTH = 200

  # Une majuscule à la première lettre (29 octobre), sans toucher au reste de la phrase
  def self.capitaliser(text)
    text = text.to_s
    text = text.dup.force_encoding(Encoding::UTF_8) if text.encoding == Encoding::BINARY # un texte venu de la console ou d'un script
    text = text.squish
    text.empty? ? text : text[0].upcase + text[1..]
  end

  normalizes :title, with: ->(title) { capitaliser(title) }

  validates :title, presence: { message: "Écrivez votre défi en une phrase" },
                    length: { maximum: TITLE_MAX_LENGTH, message: "#{TITLE_MAX_LENGTH} caractères au plus" }
  validates :progress, numericality: { in: 0..100 }

  scope :principal, -> { where(principal: true) }
  scope :open, -> { where(status: %w[in_creation in_progress]) }

  # Pose les étapes d'un découpage (IA ou catalogue) et ouvre la spirale (29 octobre)
  def poser_etapes!(step_attrs)
    transaction do
      step_attrs.each { |attrs| steps.create!(attrs.merge(done: false)) }
      update!(status: :in_progress)
    end
  end

  # Un défi terminé avec ses preuves (29 octobre) : chaque étape de la spirale a son compte rendu accepté.
  # C'est ce qui débloque le cadeau d'une marque. Les étapes passées sans compte rendu peuvent le recevoir après coup.
  def prouve?
    completed? && top_steps.all?(&:prouvee?)
  end

  def etapes_a_raconter
    top_steps.sorted.reject(&:prouvee?)
  end

  # Le trophée d'un défi terminé (29 octobre) : un par défi, nommé d'après sa catégorie
  TROPHEES = {
    "apprendre" => ["📚", "Trophée Savoir"],
    "bouger" => ["🏃", "Trophée Mouvement"],
    "creer" => ["🎨", "Trophée Création"],
    "avenir" => ["🧭", "Trophée Cap"],
    "chez-soi" => ["🏡", "Trophée Maison"],
    "lien" => ["🤝", "Trophée Entourage"]
  }.freeze
  TROPHEE_DEFAUT = ["🏆", "Trophée Défi"].freeze

  def trophee_emoji
    (TROPHEES[categorie] || TROPHEE_DEFAUT).first
  end

  # Le défi vient d'être terminé : son trophée, son bilan « Votre parcours », sa date. Une seule fois.
  def terminer!
    return if trophee.present?

    update!(trophee: (TROPHEES[categorie] || TROPHEE_DEFAUT).last, bilan: BilanRedacteur.new(self).call, termine_at: Time.current)
  end

  # Les défis à la une (29 octobre) : les intitulés les plus choisis ces derniers jours, en nombres
  Tendance = Struct.new(:titre, :categorie, :choisis, :termines, keyword_init: true)
  # Tout le monde compte, mais un intitulé n'est affiché que s'il vient du catalogue, ou s'il a été partagé par une
  # personne majeure (règle de l'US15) : jamais le texte privé de quelqu'un.
  def self.tendances(limit: 5, since: 14.days.ago)
    catalogue = ObjectifRecommande.objectifs.map { |o| ObjectifRecommande.normalize(o.texte) }.to_set
    rows = where(status: %w[in_progress completed]).where("objectives.created_at >= ?", since).joins(:user)
             .pluck(:title, :categorie, :status, :partage, "users.majeur")
    rows.group_by { |title, *_| ObjectifRecommande.normalize(title) }.filter_map do |key, items|
      next unless catalogue.include?(key) || items.any? { |_, _, _, partage, majeur| partage && majeur }

      # La catégorie : celle d'un des défis, sinon celle du catalogue pour cet intitulé
      categorie = items.map { |_, c, *_| c }.compact.first || ObjectifRecommande.objectifs.find { |o| ObjectifRecommande.normalize(o.texte) == key }&.categorie
      Tendance.new(titre: items.first[0], categorie: categorie, choisis: items.size, termines: items.count { |_, _, st, _, _| st == "completed" })
    end.sort_by { |t| [-t.choisis, -t.termines, t.titre] }.first(limit)
  end

  # Défis partagés par d'autres personnes (US15) : intitulé seul, jamais ceux d'une personne mineure
  def self.shared_titles(except_user: nil)
    scope = where(partage: true).joins(:user).where(users: { majeur: true })
    scope = scope.where.not(user_id: except_user.id) if except_user
    scope.order(:title).pluck(:title, :categorie).uniq { |title, _| title.downcase }
  end

  STATUS_LABELS = {
    "in_creation" => "En préparation",
    "in_progress" => "En cours",
    "completed" => "Terminé",
    "failed" => "Découpage impossible"
  }.freeze

  def status_label
    STATUS_LABELS[status]
  end

  # Le nouveau défi devient le principal, l'ancien ne l'est plus (un seul par personne).
  def make_principal!
    transaction do
      user.objectives.principal.where.not(id: id).update_all(principal: false)
      update!(principal: true)
    end
  end

  # Un défi sur lequel la spirale peut s'ouvrir : découpage en cours ou étapes à faire.
  def open?
    in_creation? || in_progress?
  end

  def current_step
    top_steps.where(done: false).order(:position).first
  end

  MAX_STEPS = 8
  # Plus de limite au nombre de défis ouverts (29 octobre) : on peut toujours en demander un nouveau

  # « Trop gros » (US10) : une étape plus petite prend la place de l'étape donnée,
  # qui devient la suivante, comme toutes celles d'après, dans la même spirale.
  def insert_step_before!(step, attributes)
    transaction do
      step.siblings.where("position >= ?", step.position).order(position: :desc).each do |s|
        s.update!(position: s.position + 1)
      end
      steps.create!(attributes.merge(position: step.position, parent_id: step.parent_id, done: false))
    end
  end

  # Progression en étapes faites sur étapes totales, jamais pondérée par des points (D5).
  def refresh_progress!
    total = top_steps.count
    done_count = top_steps.done.count
    attributes = { progress: total.positive? ? (done_count * 100.0 / total).round : 0 }
    attributes[:status] = :completed if total.positive? && done_count == total
    update!(attributes)
  end
end
