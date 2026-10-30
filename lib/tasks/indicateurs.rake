desc "Affiche les trois indicateurs du dossier (retour à 7 jours, étapes terminées, durée de session)"
task indicateurs: :environment do
  Indicators.compute.each do |label, value|
    shown = case value
            when nil then "pas encore de donnée"
            when Float then label.include?("(s)") ? value.round : "#{(value * 100).round} %"
            else value
            end
    puts "#{label.ljust(30)} #{shown}"
  end
  puts "Événements enregistrés : #{Event.count}"

  # Le mode nuit (30 octobre) : clair, par défaut, contre nuit, choisi dans Compte
  puts
  puts "Thème d'interface".ljust(30) + User::THEMES_UI.map { |t| t.rjust(10) }.join
  Indicators.par_theme.values.first.keys.each do |label|
    ligne = User::THEMES_UI.map do |theme|
      value = Indicators.par_theme[theme][label]
      shown = case value
              when nil then "—"
              when Float then label.include?("(s)") ? value.round.to_s : "#{(value * 100).round} %"
              else value.to_s
              end
      shown.rjust(10)
    end
    puts label.ljust(30) + ligne.join
  end
end
