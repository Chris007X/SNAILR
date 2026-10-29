# Marques partenaires exemple (29 octobre), lues dans config/marques_partenaires.yml. Fictives tant qu'aucun partenaire n'est signé.
# Modèle « défis soutenus » : une marque soutient quelques défis du catalogue ; son cadeau ou sa promotion se débloque
# quand la personne termine l'un d'eux. Les points restent une mesure interne, jamais une condition.
# Distinct du catalogue Offre (US17), dormant, à fusionner quand un partenaire signe.
module MarquePartenaire
  Marque = Struct.new(:slug, :nom, :categorie, :secteur, :description, :offre, :valeur, :intitule, :texte, :couleur, :defis, :code, keyword_init: true) do
    def promo?
      offre == "promo"
    end

    def cadeau?
      offre == "cadeau"
    end

    def categorie_nom
      ObjectifRecommande.categorie(categorie)&.nom
    end

    # Ce que la bulle montre : « -30 % » ou « Cadeau »
    def bulle
      promo? ? valeur : "Cadeau"
    end

    # La première lettre du nom, en guise de logo, sur la couleur de la marque
    def initiale
      nom.first
    end

    def defis_soutenus
      Array(defis)
    end

    def soutient?(title)
      defis_normalises.include?(ObjectifRecommande.normalize(title))
    end

    def defis_normalises
      @defis_normalises ||= defis_soutenus.map { |d| ObjectifRecommande.normalize(d) }
    end

    # Le cadeau est débloqué dès qu'un des défis soutenus est terminé
    # Débloqué par un défi soutenu terminé avec ses preuves (29 octobre) : chaque étape racontée
    def debloquee_par?(user)
      user.objectives.where(status: :completed).any? { |o| soutient?(o.title) && o.prouve? }
    end

    # L'état de chaque défi soutenu pour une personne : son défi terminé, sinon en cours, sinon rien
    def etats_pour(user)
      miens = user.objectives.where(status: %w[in_progress completed]).to_a
      defis_soutenus.map do |titre|
        cle = ObjectifRecommande.normalize(titre)
        pareils = miens.select { |o| ObjectifRecommande.normalize(o.title) == cle }
        objective = pareils.find(&:prouve?) || pareils.find(&:completed?) || pareils.first
        { titre: titre, objective: objective, etat: objective&.status, prouve: objective&.prouve? || false,
          a_raconter: (objective&.completed? ? objective.etapes_a_raconter.size : 0) }
      end
    end

    def to_param
      slug
    end
  end

  def self.all
    @all ||= YAML.load_file(Rails.root.join("config/marques_partenaires.yml")).fetch("marques").map do |m|
      Marque.new(**m.symbolize_keys.slice(*Marque.members))
    end
  end

  def self.find(slug)
    all.find { |m| m.slug == slug }
  end

  # La marque qui soutient ce défi, s'il y en a une
  def self.pour_defi(title)
    all.find { |m| m.soutient?(title) }
  end

  # Tous les défis soutenus, avec leur marque, dans l'ordre des marques
  def self.defis_soutenus
    all.flat_map { |m| m.defis_soutenus.map { |titre| [titre, m] } }
  end

  # Ce que l'autocomplétion et Explorer envoient au navigateur pour un défi soutenu
  def self.resume(title)
    m = pour_defi(title)
    return nil unless m

    { slug: m.slug, nom: m.nom, offre: m.offre, bulle: m.bulle, couleur: m.couleur, initiale: m.initiale, cadeau: m.intitule }
  end

  def self.reload!
    @all = nil
  end
end
