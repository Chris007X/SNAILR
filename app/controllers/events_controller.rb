# Reçoit les événements envoyés par le navigateur (US06), par exemple la fermeture de session.
class EventsController < ApplicationController
  skip_before_action :track_session

  def create
    name = params[:name].to_s
    return head :unprocessable_entity unless Event::CLIENT_NAMES.include?(name)

    properties = params.fetch(:properties, {}).permit!.to_h
    properties["session_id"] = params[:session_id] if params[:session_id].present?
    properties["duree_s"] = properties["duree_s"].to_i if properties.key?("duree_s")

    if name == "session_fermee"
      record_session_close(properties)
    else
      Event.track(current_user, name, properties)
    end

    head :no_content
  end

  private

  # Une seule fermeture par session : la dernière durée connue remplace la précédente.
  def record_session_close(properties)
    existing = current_user.events
                           .where(name: "session_fermee")
                           .where("properties->>'session_id' = ?", properties["session_id"])
                           .order(:created_at).last
    if existing
      existing.update(properties: existing.properties.merge(properties))
    else
      Event.track(current_user, "session_fermee", properties)
    end
  end
end
