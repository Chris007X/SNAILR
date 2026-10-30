# Marques partenaires exemple (29 octobre), lues dans config/marques_partenaires.yml. Fictives tant qu'aucun partenaire n'est signé.
# Modèle « défis soutenus » : une marque soutient quelques défis du catalogue ; son cadeau ou sa promotion se débloque
# quand la personne termine l'un d'eux. Les points restent une mesure interne, jamais une condition.
# Distinct du catalogue Offre (US17), dormant, à fusionner quand un partenaire signe.
module MarquePartenaire
  # Les logos imaginaires (30 octobre) : un pictogramme blanc dessiné pour chaque marque, posé sur sa tuile de couleur.
  # Tracés sur une grille de 24 px, en traits ronds ; les marques sans dessin gardent leur initiale.
  PICTOS = {
    # Des touches de piano
    "clavier-et-co" => '<rect x="3" y="5" width="18" height="14" rx="2"/><path d="M9 13v6M15 13v6"/>' \
                       '<rect x="7.5" y="5" width="3" height="8" rx="0.8" fill="currentColor" stroke="none"/>' \
                       '<rect x="13.5" y="5" width="3" height="8" rx="0.8" fill="currentColor" stroke="none"/>',
    # Une foulée lancée, et ses traits de vitesse
    "foulee" => '<path d="M4 19c4.5 0 6.5-2.5 8.5-6S16.5 6 21 6"/><path d="M3 8h5M3 12.5h3.5"/>',
    # Un croissant de lune et une petite étoile
    "papier-lune" => '<path d="M20.5 13.3A8.5 8.5 0 1 1 10.7 3.5a6.6 6.6 0 0 0 9.8 9.8z" fill="currentColor" stroke="none"/>' \
                     '<path d="M17 3.5v3M15.5 5h3"/>',
    # Une boussole qui indique le cap
    "cap-metier" => '<circle cx="12" cy="12" r="9"/><path d="M15.8 8.2l-2.1 5.5-5.5 2.1 2.1-5.5z" fill="currentColor"/>',
    # Une pousse, deux feuilles, un peu de terre
    "potager-urbain" => '<path d="M12 20v-8M7 20h10"/>' \
                        '<path d="M12 12c0-3.8-2.7-6-7-6 0 3.8 2.7 6 7 6zM12 14.5c0-3 2.3-5 6.5-5 0 3-2.3 5-6.5 5z" fill="currentColor"/>',
    # Une maison et un cœur : l'atelier où l'on partage
    "atelier-partage" => '<path d="M3 11l9-7 9 7M5 9.5V20h14V9.5"/>' \
                         '<path d="M12 17.5s-3.4-2-3.4-4.2a1.8 1.8 0 0 1 3.4-.9 1.8 1.8 0 0 1 3.4.9c0 2.2-3.4 4.2-3.4 4.2z" fill="currentColor" stroke="none"/>'
  }.freeze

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

    # Le logo imaginaire de la marque, en SVG (30 octobre) ; nil sans dessin, l'initiale prend alors sa place
    def picto_svg
      dessin = PICTOS[slug]
      return nil unless dessin

      '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" ' \
        "stroke-linejoin=\"round\" aria-hidden=\"true\">#{dessin}</svg>"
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

    { slug: m.slug, nom: m.nom, offre: m.offre, bulle: m.bulle, couleur: m.couleur, initiale: m.initiale, picto: m.picto_svg, cadeau: m.intitule }
  end

  def self.reload!
    @all = nil
  end
end
