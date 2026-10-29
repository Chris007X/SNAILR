# Marques partenaires exemple (29 octobre), lues dans config/marques_partenaires.yml : une par catégorie,
# avec une promotion ou un cadeau débloqué par un nombre de points. Fictives tant qu'aucun partenaire n'est signé.
# Distinct du catalogue Offre (US17), qui reste la source des offres affichées sous la spirale.
module MarquePartenaire
  Marque = Struct.new(:slug, :nom, :categorie, :secteur, :description, :offre, :valeur, :intitule, :texte, :points, :couleur, keyword_init: true) do
    def promo?
      offre == "promo"
    end

    def cadeau?
      offre == "cadeau"
    end

    def categorie_nom
      ObjectifRecommande.categorie(categorie)&.nom
    end

    # Ce que la bulle montre à côté de l'icône : « -30 % » ou « Cadeau »
    def bulle
      promo? ? valeur : "Cadeau"
    end

    # La première lettre du nom, en guise de logo, sur la couleur de la marque
    def initiale
      nom.first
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

  def self.pour_categorie(slug)
    all.find { |m| m.categorie == slug }
  end

  # Ce que l'autocomplétion envoie au navigateur pour un objectif de cette catégorie
  def self.resume(categorie_slug)
    m = pour_categorie(categorie_slug)
    return nil unless m

    { slug: m.slug, nom: m.nom, offre: m.offre, bulle: m.bulle }
  end

  def self.reload!
    @all = nil
  end
end
