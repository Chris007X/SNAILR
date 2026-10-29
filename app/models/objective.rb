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
  MAX_OPEN = 5

  normalizes :title, with: ->(title) { title.squish }

  validates :title, presence: { message: "Écrivez votre défi en une phrase" },
                    length: { maximum: TITLE_MAX_LENGTH, message: "#{TITLE_MAX_LENGTH} caractères au plus" }
  validates :progress, numericality: { in: 0..100 }
  validate :open_limit, on: :create

  scope :principal, -> { where(principal: true) }
  scope :open, -> { where(status: %w[in_creation in_progress]) }

  # Pose les étapes d'un découpage (IA ou catalogue) et ouvre la spirale (29 octobre)
  def poser_etapes!(step_attrs)
    transaction do
      step_attrs.each { |attrs| steps.create!(attrs.merge(done: false)) }
      update!(status: :in_progress)
    end
  end

  # Palmarès des défis (29 octobre) : les intitulés les plus terminés, en nombres, sans jamais classer une personne.
  # Les intitulés sont regroupés sans accent ni casse ; « cette semaine » s'appuie sur la date de dernière mise à jour.
  Palmares = Struct.new(:titre, :termines, :semaine, :en_chemin, keyword_init: true)
  def self.palmares(limit: 10, since: 7.days.ago)
    rows = where(status: %w[completed in_progress]).pluck(:title, :status, :updated_at)
    rows.group_by { |title, _, _| ObjectifRecommande.normalize(title) }.map do |_, items|
      Palmares.new(
        titre: items.first[0],
        termines: items.count { |_, status, _| status == "completed" },
        semaine: items.count { |_, status, at| status == "completed" && at >= since },
        en_chemin: items.count { |_, status, _| status == "in_progress" }
      )
    end.sort_by { |p| [-p.termines, -p.en_chemin, p.titre] }.first(limit)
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

  private

  # Au plus 5 défis ouverts par personne (US13) : les terminés et les échecs ne comptent pas.
  def open_limit
    return unless open? && user && user.objectives.open.count >= MAX_OPEN

    errors.add(:base, "Vous avez #{MAX_OPEN} défis ouverts. Terminez-en un ou changez de défi principal")
  end

  public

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
