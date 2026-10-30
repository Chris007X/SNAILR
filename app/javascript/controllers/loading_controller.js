import { Controller } from "@hotwired/stimulus"

// Attente du découpage (US02) : la phrase suit ce que fait SnailR pendant l'appel au modèle.
// Les phrases changent toutes les 2,5 s et s'arrêtent sur la dernière ; la spirale arrive en direct par Turbo.
//
// Vérification de secours (30 octobre, constaté en ligne) : l'IA répond en deux secondes environ, parfois avant que la page
// ait fini de charger et de s'abonner aux mises à jour en direct. Le message est alors perdu et la spirale d'attente
// tournait sans fin. Toutes les 3 s, la page est redemandée au serveur ; dès qu'elle n'attend plus (étapes posées,
// ou échec du découpage), elle s'affiche. Au bout de 3 minutes, la phrase le dit au lieu de tourner pour rien.
const INTERVALLE_MS = 3000
const ABANDON_MS = 3 * 60 * 1000

export default class extends Controller {
  static targets = ["text"]
  static values = { sub: Boolean }

  connect() {
    const steps = this.subValue
      ? ["Je relis cette étape", "Je la coupe en cinq petits pas", "Je garde le premier sous 30 minutes", "Je vérifie que tout s'enchaîne"]
      : ["Je lis votre défi", "Je cherche une première étape de moins de 30 minutes", "Je varie les étapes pour ne pas vous lasser", "Je vérifie que chaque étape est faisable", "Presque prêt"]
    let i = 0
    this.timer = setInterval(() => {
      i = Math.min(i + 1, steps.length - 1)
      this.textTarget.textContent = steps[i]
      if (i === steps.length - 1) clearInterval(this.timer)
    }, 2500)

    this.debut = Date.now()
    this.verification = setTimeout(() => this.verifier(), INTERVALLE_MS)
  }

  disconnect() {
    clearInterval(this.timer)
    clearTimeout(this.verification)
    this.arrete = true
  }

  // La page attend-elle encore ? Sinon, on l'affiche telle que le serveur la rend maintenant
  async verifier() {
    if (this.arrete) return
    if (Date.now() - this.debut > ABANDON_MS) {
      clearInterval(this.timer)
      this.textTarget.textContent = "C'est plus long que prévu. Rechargez la page dans un instant."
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
