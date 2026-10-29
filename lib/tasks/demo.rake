namespace :demo do
  desc "Prépare le compte de démonstration et affiche le lien qui l'ouvre (HOST=snailr.onrender.com pour l'adresse publique)"
  task preparer: :environment do
    resultat = DemoPreparer.call(host: ENV.fetch("HOST", "localhost:3000"))
    puts "Compte de démonstration prêt : #{resultat.user.objectives.count} défis, #{resultat.user.total_xp} points internes."
    puts "Ouvrir ce lien sur l'appareil de la présentation :"
    puts resultat.lien
  end
end
