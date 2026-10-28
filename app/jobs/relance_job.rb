# Tourne toutes les heures (config/recurring.yml) et envoie les relances dues (US07).
class RelanceJob < ApplicationJob
  queue_as :default

  def perform
    sent = RelanceScheduler.run
    Rails.logger.info("RelanceJob : #{sent} relance(s) envoyée(s)")
  end
end
