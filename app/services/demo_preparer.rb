# Le compte de démonstration (29 octobre), prêt pour une présentation :
# un défi en cours à l'étape 2 (pour montrer le coup de pouce), un défi soutenu à 4 sur 5 (pour débloquer le cadeau en direct),
# de la place pour taper un défi libre. Ne touche à aucun autre compte. Relançable : il remet le compte à neuf.
class DemoPreparer
  TOKEN = "demonstration-snailr"
  Resultat = Struct.new(:user, :lien, keyword_init: true)

  def self.call(host: "localhost:3000", protocol: nil)
    user = User.find_or_initialize_by(anonymous_token: TOKEN)
    user.assign_attributes(majeur: true, variante: "B", onboarded_at: Time.current, offres_ok: true)
    user.save!
    user.objectives.destroy_all
    user.update!(total_xp: 0)

    poser(user, "Apprendre le piano", "apprendre", faites: 1, principal: true)
    poser(user, "Courir 5 kilomètres sans m'arrêter", "bouger", faites: 4)

    lien = Rails.application.routes.url_helpers.relance_link_url(
      token: user.relance_token!, action_name: "ouvrir",
      host: host, protocol: protocol || (host.start_with?("localhost") ? "http" : "https")
    )
    Resultat.new(user: user, lien: lien)
  end

  # Un défi avec ses cinq étapes du catalogue pré-découpé, les premières faites, les points gagnés comptés
  def self.poser(user, titre, categorie, faites:, principal: false)
    etapes = CatalogueDecoupe.pour(titre) || (1..5).map { |i| { position: i, title: "Étape #{i} de #{titre}", kind: "action", duration_min: 15 } }
    objective = user.objectives.create!(title: titre, categorie: categorie, status: :in_progress)
    # Principal avant les étapes : ses points sont doublés dès la première, comme en vrai
    objective.make_principal! if principal
    etapes.each_with_index do |attrs, i|
      step = objective.steps.create!(attrs.merge(done: false))
      next unless i < faites

      step.update!(done: true, done_at: (faites - i).days.ago)
      # Chaque étape faite a son compte rendu accepté (29 octobre) : c'est ce qui prouve le défi et débloque le cadeau
      step.reponses.create!(contenus: ["Fait en #{step.duration_min.to_i.positive? ? step.duration_min : 15} minutes, sans difficulté particulière."], verdict: "acceptee")
      # Les points et ce que l'étape a rapporté, comme en vrai, sans événement de mesure
      Scoring.award!(user, step, track: false)
    end
    objective.refresh_progress!
    objective
  end
end
