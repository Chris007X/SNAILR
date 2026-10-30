namespace :catalogue do
  desc "Pré-découpe les défis du catalogue dans config/catalogue_decoupe.yml (CONCURRENCY=3, FORCE=1 pour tout refaire)"
  task predecouper: :environment do
    manquants = ObjectifRecommande.objectifs.count { |o| CatalogueDecoupe.pour(o.texte).nil? }
    puts "#{CatalogueDecoupe.count} défis déjà découpés, #{manquants} à faire"
    total = CatalogueDecoupe.predecouper!(concurrency: ENV.fetch("CONCURRENCY", "3").to_i, force: ENV["FORCE"] == "1") do |titre, result|
      puts "#{result.success? ? "ok " : "KO "} #{titre}#{result.success? ? "" : " : #{result.error}"}"
    end
    puts "#{total} défis découpés dans #{CatalogueDecoupe::PATH}"
  end

  desc "Écrit les trois questions de « C'est fait » pour les étapes du catalogue qui n'en ont pas (CONCURRENCY=3, FORCE=1 pour tout refaire)"
  task questionner: :environment do
    CatalogueDecoupe.questionner!(concurrency: ENV.fetch("CONCURRENCY", "3").to_i, force: ENV["FORCE"] == "1") do |titre, ok|
      puts "#{ok ? "ok " : "KO "} #{titre}"
    end
    sans = CatalogueDecoupe.entries.sum { |_, e| e["etapes"].count { |et| et["type"] != "reponse" && Array(et["questions"]).empty? } }
    puts "#{sans} étapes encore sans questions dans #{CatalogueDecoupe::PATH}"
  end
end

namespace :catalogue do
  desc "Écrit les mots-clés de l'aperçu du parcours pour les étapes du catalogue qui n'en ont pas (CONCURRENCY=3, FORCE=1 pour tout refaire)"
  task mots_cles: :environment do
    CatalogueDecoupe.mots_cles!(concurrency: ENV.fetch("CONCURRENCY", "3").to_i, force: ENV["FORCE"] == "1") do |titre, mots|
      puts "#{mots ? "ok " : "KO "} #{titre}#{mots ? " : #{mots.sort.map(&:last).join(" · ")}" : ""}"
    end
    sans = CatalogueDecoupe.entries.sum { |_, e| e["etapes"].count { |et| et["mot_cle"].blank? } }
    puts "#{sans} étapes encore sans mot-clé dans #{CatalogueDecoupe::PATH}"
  end
end
