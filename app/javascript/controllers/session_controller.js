import { Controller } from "@hotwired/stimulus"

// Mesure (US06) : à la fermeture de l'onglet ou au passage en arrière-plan,
// envoie la durée de la session au serveur.
export default class extends Controller {
  static values = { id: String, startedAt: Number, url: String }

  connect() {
    this.onVisibility = () => { if (document.visibilityState === "hidden") this.close() }
    this.onPageHide = () => this.close()
    document.addEventListener("visibilitychange", this.onVisibility)
    window.addEventListener("pagehide", this.onPageHide)
  }

  disconnect() {
    document.removeEventListener("visibilitychange", this.onVisibility)
    window.removeEventListener("pagehide", this.onPageHide)
  }

  close() {
    if (!this.idValue || !navigator.sendBeacon) return

    const body = new FormData()
    body.append("authenticity_token", document.querySelector("meta[name=csrf-token]").content)
    body.append("name", "session_fermee")
    body.append("session_id", this.idValue)
    body.append("properties[duree_s]", Math.round((Date.now() - this.startedAtValue * 1000) / 1000))
    navigator.sendBeacon(this.urlValue, body)
  }
}
