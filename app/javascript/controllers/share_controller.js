import { Controller } from "@hotwired/stimulus"

// Partager un objectif comme sur tous les sites : la feuille de partage du téléphone (Web Share),
// sinon le lien copié dans le presse-papiers. Le lien ouvre l'accueil avec l'objectif déjà écrit.
export default class extends Controller {
  static targets = ["feedback"]
  static values = { title: String, url: String, objectiveId: Number }

  async share() {
    const text = `Mon prochain défi sur SnailR : « ${this.titleValue} ». Et vous ?`
    let via = null

    if (navigator.share) {
      try {
        await navigator.share({ title: "SnailR", text, url: this.urlValue })
        via = "feuille_de_partage"
      } catch (_) {
        return // partage annulé
      }
    } else {
      // Ordinateur : le lien est copié, avec un repli pour les navigateurs qui refusent le presse-papiers
      via = (await this.copy(`${text} ${this.urlValue}`)) ? "lien_copie" : "lien_non_copie"
      this.say(via === "lien_copie" ? "Lien copié" : "Copie impossible")
    }

    this.track(via)
  }

  async copy(value) {
    try {
      await navigator.clipboard.writeText(value)
      return true
    } catch (_) {
      const area = document.createElement("textarea")
      area.value = value
      area.setAttribute("readonly", "")
      area.style.position = "fixed"
      area.style.opacity = "0"
      document.body.appendChild(area)
      area.select()
      const ok = document.execCommand("copy")
      area.remove()
      return ok
    }
  }

  say(message) {
    if (!this.hasFeedbackTarget) return
    this.feedbackTarget.textContent = message
    setTimeout(() => { this.feedbackTarget.textContent = "" }, 2000)
  }

  track(via) {
    const body = new FormData()
    body.append("name", "objectif_partage")
    body.append("properties[objectif_id]", this.objectiveIdValue)
    body.append("properties[via]", via)
    fetch("/events", {
      method: "POST",
      headers: { "X-CSRF-Token": document.querySelector("meta[name=csrf-token]").content },
      body
    }).catch(() => {})
  }
}
