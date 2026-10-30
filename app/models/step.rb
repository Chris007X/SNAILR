class Step < ApplicationRecord
  belongs_to :objective
  belongs_to :parent, class_name: "Step", optional: true
  has_many :substeps, class_name: "Step", foreign_key: :parent_id, dependent: :destroy
  has_one :intention, dependent: :destroy
  has_many :reponses, dependent: :destroy

  validates :done, inclusion: { in: [false, true] }
  validates :position, numericality: { greater_than_or_equal_to: 1 }
  validates :kind, inclusion: { in: ObjectiveSplitter::KINDS }, allow_nil: true
  validates :duration_min, numericality: { greater_than_or_equal_to: 0, only_integer: true }, allow_nil: true
  validates :substeps_status, inclusion: { in: %w[pending ready failed] }, allow_nil: true
  validate :never_undone
  validate :depth_limit

  scope :done, -> { where(done: true) }
  scope :sorted, -> { order(:position) }
  scope :top_level, -> { where(parent_id: nil) }

  # Les étapes du même niveau : celles de la spirale (parent nul) ou de la même sous-spirale.
  def siblings
    objective.steps.where(parent_id: parent_id)
  end

  def sub?
    parent_id.present?
  end

  # L'étape en cours est la première non faite de son niveau. Seule elle peut être validée (US04).
  def current?
    !done && siblings.where(done: false).order(:position).first == self
  end

  # Redécoupable : une étape de la spirale, pas encore faite, sans sous-étapes (profondeur 2, US11).
  def splittable?
    !sub? && !done && substeps_status.nil?
  end

  def substeps_ready?
    substeps_status == "ready"
  end

  # Étape de type « réponse » (US24) : des champs à remplir plutôt qu'un « C'est fait »
  def reponse?
    kind == "reponse"
  end

  # « C'est fait » ouvre trois questions (29 octobre) : celles de l'étape quand le découpage ou le catalogue les a écrites,
  # sinon celles de son type. Aucun appel au modèle pour les poser ; un seul pour relire les réponses.
  QUESTIONS = {
    "action" => ["Qu'avez-vous fait, concrètement ?", "Combien de temps ça a pris ?", "Qu'est-ce qui a été le plus facile, ou le plus dur ?"],
    "defi" => ["Qu'avez-vous réussi à faire ?", "Combien d'essais, ou combien de temps ?", "Qu'est-ce que vous referiez autrement ?"],
    "lecture" => ["Qu'avez-vous lu ou regardé (titre, auteur) ?", "Combien de temps y avez-vous passé ?", "Une idée que vous en retenez ?"],
    "quiz" => ["Quelle était la question la plus facile ?", "Laquelle vous a fait hésiter ?", "Qu'avez-vous appris ?"],
    "preuve" => ["Qu'est-ce qui montre que c'est fait ?", "Où peut-on le voir (lien, lieu) ?", "Qu'en pensez-vous ?"],
    "pause" => ["Qu'avez-vous fait pendant cette pause ?", "Combien de temps ?", "Comment vous sentez-vous après ?"]
  }.freeze
  QUESTIONS_DEFAUT = ["Qu'avez-vous fait, concrètement ?", "Combien de temps ça a pris ?", "Qu'en pensez-vous ?"].freeze

  # Le mot-clé de l'étape, dans la légende de l'aperçu (30 octobre) : celui de l'IA ou du catalogue, sinon tiré de l'intitulé
  MOT_CLE_LONGUEUR = 2..22
  MOTS_VIDES = %w[un une des le la les de du d l au aux à a en pour par sur sous avec sans son sa ses votre vos mon ma mes
                  ton ta tes leur leurs ce cet cette ces qui que dans et ou se s y chaque].freeze

  def mot_cle_affiche
    mot_cle.presence || self.class.mot_cle_de(title)
  end

  # « Lister trois raisons personnelles de… » → « Trois raisons » : le verbe et les petits mots ôtés, deux mots gardés
  def self.mot_cle_de(titre)
    mots = titre.to_s.gsub(/[«»"“”().,:;!?]/, " ").split.drop(1)
    mots = mots.map { |m| m.sub(/\A[cdjlmnst]['’]/i, "") }.reject { |m| m.empty? || MOTS_VIDES.include?(m.downcase) }
    cle = mots.first(2).join(" ")
    cle = mots.first.to_s if cle.length > MOT_CLE_LONGUEUR.max
    cle = cle[0, MOT_CLE_LONGUEUR.max]
    cle.present? ? cle[0].upcase + cle[1..] : nil
  end

  def champs_list
    return champs if champs.is_a?(Array) && champs.any?
    return ["Votre réponse"] if reponse?

    QUESTIONS[kind] || QUESTIONS_DEFAUT
  end

  # Une étape se finit par son compte rendu, relu par l'app (29 octobre) : c'est sa preuve. Une sous-étape aussi.
  # Une étape faite sans compte rendu accepté (« Passer à la suite ») reste faite, mais n'est pas prouvée.
  def prouvee?
    return substeps.all?(&:prouvee?) if substeps.any? && reponses.acceptees.none?

    reponses.acceptees.exists?
  end

  # Un lien est attendu quand l'étape parle de lire, regarder, écouter, filmer ou publier quelque chose (29 octobre)
  LIEN_ATTENDU = /\b(lire|lis|lisez|lecture|article|livre|regarder|regardez|visionner|vid[ée]o|filmer|filmez|film|podcast|écouter|écoutez|publier|publiez|poster|postez|site|page web|tutoriel|tuto|cours en ligne|documentaire|conférence|interview|épisode)\b/i
  def lien_attendu?
    kind == "lecture" || title.to_s.match?(LIEN_ATTENDU)
  end

  # L'app peut écrire le support d'une étape (29 octobre) : une lecture, ou une fiche, une liste, des phrases, une checklist
  FICHE_POSSIBLE = /\b(fiche|liste|vocabulaire|phrases?|expressions?|checklist|mots|règles|recette|mémo|résumé|glossaire|lexique|formules?)\b/i
  # Une étape qui demande d'installer une application : la fiche nomme des applications réelles, avec un lien de recherche
  APPLICATIONS = /\b(télécharger|installer|application|appli|app)\b/i
  def fiche_possible?
    !reponse? && (kind == "lecture" || title.to_s.match?(FICHE_POSSIBLE) || applications?)
  end

  # Des tutos et ressources du web pour les étapes à faire (29 octobre), pas pour une réponse à écrire ni une pause
  RESSOURCES_KINDS = %w[action defi lecture quiz preuve].freeze
  def ressources_possibles?
    RESSOURCES_KINDS.include?(kind)
  end

  def applications?
    !reponse? && title.to_s.match?(APPLICATIONS)
  end

  def reponse_acceptee
    reponses.acceptees.order(:created_at).last
  end

  def aides_count
    reponses.where(verdict: "aidee").count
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

  # Profondeur limitée à 2 : une sous-étape n'a pas de sous-étapes.
  def depth_limit
    errors.add(:parent, "une sous-étape ne peut pas être redécoupée") if parent&.sub?
  end
end
