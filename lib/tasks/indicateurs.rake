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
end
