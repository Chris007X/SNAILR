namespace :relances do
  desc "Envoie maintenant les relances dues (ce que RelanceJob fait toutes les heures)"
  task envoyer: :environment do
    sent = RelanceScheduler.run
    puts "#{sent} relance(s) envoyée(s)"
    puts "En développement, les e-mails sont écrits dans tmp/mails" if Rails.env.development?
  end
end
