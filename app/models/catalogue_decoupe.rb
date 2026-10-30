# Les défis du catalogue, pré-découpés (29 octobre) : leur spirale s'ouvre sans appel à l'IA ni attente.
# Lu dans config/catalogue_decoupe.yml, produit par `bin/rails catalogue:predecouper` et relisible dans le dépôt.
# Clé : l'intitulé normalisé (sans accent ni casse), le même qui sert à la recherche.
module CatalogueDecoupe
  PATH = Rails.root.join("config/catalogue_decoupe.yml")

  # Les étapes prêtes pour un intitulé, au format attendu par Objective#poser_etapes!, ou nil
  def self.pour(title)
    entry = entries[ObjectifRecommande.normalize(title)]
    return nil unless entry

    entry["etapes"].map do |e|
      { position: e["numero"], title: e["intitule"], duration_min: e["duree_min"], kind: e["type"],
        champs: (e["type"] == "reponse" ? e["champs"] : e["questions"]), mot_cle: e["mot_cle"] }
    end
  end

  def self.entries
    @entries ||= (File.exist?(PATH) ? (YAML.load_file(PATH) || {}).fetch("defis", {}) : {})
  end

  def self.count
    entries.size
  end

  def self.reload!
    @entries = nil
  end

  # Pour les tests : aucun défi pré-découpé, le découpage passe par l'IA (factice) comme avant
  def self.desactiver!
    @entries = {}
  end

  # Pour les tests : un catalogue de remplacement le temps du bloc
  def self.avec(entries_hash)
    previous = @entries
    @entries = entries_hash
    yield
  ensure
    @entries = previous
  end

  # Découpe les défis du catalogue qui ne le sont pas encore, à plusieurs à la fois, et écrit le fichier au fur et à mesure.
  # Appelle le bloc avec (titre, résultat) pour chaque défi traité.
  def self.predecouper!(concurrency: 3, force: false, splitter: ObjectiveSplitter)
    reload!
    todo = ObjectifRecommande.objectifs.reject { |o| !force && entries.key?(ObjectifRecommande.normalize(o.texte)) }
    queue = Queue.new
    todo.each { |o| queue << o }
    lock = Mutex.new

    workers = Array.new([concurrency, 1].max) do
      Thread.new do
        while (objectif = (queue.pop(true) rescue nil))
          result = splitter.new(objectif.texte).call
          lock.synchronize do
            if result.success?
              entries[ObjectifRecommande.normalize(objectif.texte)] = {
                "titre" => objectif.texte,
                "categorie" => objectif.categorie,
                "etapes" => result.steps.map { |s|
                  { "numero" => s[:position], "type" => s[:kind], "intitule" => s[:title], "duree_min" => s[:duration_min] }
                    .merge(s[:champs] ? { (s[:kind] == "reponse" ? "champs" : "questions") => s[:champs] } : {})
                }
              }
              save!
            end
            yield(objectif.texte, result) if block_given?
          end
        end
      end
    end
    workers.each(&:join)
    count
  end

  # Ajoute les trois questions de « C'est fait » aux étapes du catalogue qui n'en ont pas (29 octobre), un appel par défi,
  # sans refaire le découpage. Appelle le bloc avec (titre, ok?) pour chaque défi traité.
  # Un chat neuf par défi : un chat partagé garde l'historique, et les questions d'un défi passaient dans un autre.
  # force: true refait les questions de tous les défis.
  def self.questionner!(concurrency: 3, force: false, chat_factory: -> { ObjectiveSplitter.chat_rapide })
    entries.each_value { |e| e["etapes"].each { |et| et.delete("questions") } } if force
    todo = entries.select { |_, e| e["etapes"].any? { |et| et["type"] != "reponse" && Array(et["questions"]).empty? } }
    queue = Queue.new
    todo.each { |key, e| queue << [key, e] }
    lock = Mutex.new

    workers = Array.new([concurrency, 1].max) do
      Thread.new do
        while ((key, entry) = (queue.pop(true) rescue nil))
          questions = QuestionsRedacteur.new(entry["titre"], entry["etapes"], chat: chat_factory.call).call
          lock.synchronize do
            if questions
              entry["etapes"].each { |et| et["questions"] = questions[et["numero"]] if et["type"] != "reponse" && questions[et["numero"]] }
              save!
            end
            yield(entry["titre"], !questions.nil?) if block_given?
          end
        end
      end
    end
    workers.each(&:join)
    count
  end

  # Les mots-clés de l'aperçu du parcours (30 octobre), pour les étapes du catalogue qui n'en ont pas : un appel par défi.
  # Un chat neuf par défi, comme pour les questions. force: true refait tous les mots-clés.
  def self.mots_cles!(concurrency: 3, force: false, chat_factory: -> { ObjectiveSplitter.chat_rapide })
    entries.each_value { |e| e["etapes"].each { |et| et.delete("mot_cle") } } if force
    todo = entries.select { |_, e| e["etapes"].any? { |et| et["mot_cle"].blank? } }
    queue = Queue.new
    todo.each { |key, e| queue << [key, e] }
    lock = Mutex.new

    workers = Array.new([concurrency, 1].max) do
      Thread.new do
        while ((key, entry) = (queue.pop(true) rescue nil))
          mots = MotsClesRedacteur.new(entry["titre"], entry["etapes"], chat: chat_factory.call).call
          lock.synchronize do
            if mots
              entry["etapes"].each { |et| et["mot_cle"] = mots[et["numero"]] if mots[et["numero"]] }
              save!
            end
            yield(entry["titre"], mots) if block_given?
          end
        end
      end
    end
    workers.each(&:join)
    count
  end

  # Pour les tests : rien n'est écrit sur le disque le temps du bloc
  def self.stub_save
    @sans_ecriture = true
    yield
  ensure
    @sans_ecriture = false
  end

  def self.save!
    return if @sans_ecriture

    ordered = entries.sort_by { |_, e| [ObjectifRecommande.categories.index { |c| c.slug == e["categorie"] } || 99, e["titre"]] }.to_h
    File.write(PATH, { "defis" => ordered }.to_yaml(line_width: -1))
  end
end
