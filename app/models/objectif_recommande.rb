# Catégories et objectifs recommandés par l'app (US22), lus dans config/objectifs_recommandes.yml.
module ObjectifRecommande
  Categorie = Struct.new(:slug, :nom, :objectifs, keyword_init: true)
  Objectif = Struct.new(:texte, :categorie, :categorie_nom, keyword_init: true)

  def self.categories
    @categories ||= YAML.load_file(Rails.root.join("config/objectifs_recommandes.yml")).fetch("categories").map do |c|
      Categorie.new(slug: c["slug"], nom: c["nom"], objectifs: c["objectifs"])
    end
  end

  def self.objectifs
    @objectifs ||= categories.flat_map do |c|
      c.objectifs.map { |texte| Objectif.new(texte: texte, categorie: c.slug, categorie_nom: c.nom) }
    end
  end

  def self.categorie(slug)
    categories.find { |c| c.slug == slug }
  end

  # Recherche sans accent ni casse, sur les catégories et les objectifs
  def self.search(query, categorie: nil)
    q = normalize(query)
    pool = categorie ? objectifs.select { |o| o.categorie == categorie } : objectifs

    {
      categories: categorie ? [] : categories.select { |c| q.blank? || normalize(c.nom).include?(q) },
      objectifs: pool.select { |o| q.blank? || normalize(o.texte).include?(q) || normalize(o.categorie_nom).include?(q) }
    }
  end

  def self.normalize(text)
    str = text.to_s
    str = str.dup.force_encoding(Encoding::UTF_8) if str.encoding == Encoding::ASCII_8BIT
    I18n.transliterate(str).downcase.squish
  end

  def self.reload!
    @categories = nil
    @objectifs = nil
  end
end
