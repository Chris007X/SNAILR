import { Controller } from "@hotwired/stimulus"

// Attente du découpage (US02) : la spirale se trace pendant l'appel au modèle (spiral_controller, mode attente) et arrive
// en direct par Turbo. Plus de phrases qui défilent (30 octobre) : ce sont les étapes de la spirale qui montrent que ça avance.
//
// Vérification de secours (30 octobre, constaté en ligne) : l'IA répond en deux secondes environ, parfois avant que la page
// ait fini de charger et de s'abonner aux mises à jour en direct. Le message est alors perdu et la spirale d'attente
// tournait sans fin. Toutes les 3 s, la page est redemandée au serveur ; dès qu'elle n'attend plus (étapes posées,
// ou échec du découpage), elle s'affiche. Au bout de 3 minutes, une phrase le dit au lieu de tourner pour rien.
const INTERVALLE_MS = 3000
const ABANDON_MS = 3 * 60 * 1000

export default class extends Controller {
  static targets = ["text"]

  connect() {
    this.debut = Date.now()
    this.verification = setTimeout(() => this.verifier(), INTERVALLE_MS)
  }

  disconnect() {
    clearTimeout(this.verification)
    this.arrete = true
  }

  // La page attend-elle encore ? Sinon, on l'affiche telle que le serveur la rend maintenant
  async verifier() {
    if (this.arrete) return
    if (Date.now() - this.debut > ABANDON_MS) {
      this.textTarget.textContent = "C'est plus long que prévu. Rechargez la page dans un instant."
      this.textTarget.hidden = false
      return
    }

    try {
      const reponse = await fetch(window.location.href, { headers: { Accept: "text/html" }, cache: "no-store" })
      if (this.arrete) return
      if (reponse.ok) {
        const html = await reponse.text()
        if (this.arrete) return
        if (!html.includes('class="spiral-loading"')) {
          this.arrete = true
          if (window.Turbo) window.Turbo.visit(window.location.href, { action: "replace" })
          else window.location.reload()
          return
        }
      }
    } catch (_) {
      // Réseau coupé un instant : on réessaie au tour suivant
    }
    this.verification = setTimeout(() => this.verifier(), INTERVALLE_MS)
  }
}
