import { Controller } from "@hotwired/stimulus"

// Attente du découpage (US02) : la phrase suit ce que fait SnailR pendant l'appel au modèle.
// Les phrases changent toutes les 2,5 s et s'arrêtent sur la dernière ; la spirale arrive en direct par Turbo.
export default class extends Controller {
  static targets = ["text"]
  static values = { sub: Boolean }

  connect() {
    const steps = this.subValue
      ? ["Je relis cette étape", "Je la coupe en cinq petits pas", "Je garde le premier sous 30 minutes", "Je vérifie que tout s'enchaîne"]
      : ["Je lis votre objectif", "Je cherche une première étape de moins de 30 minutes", "Je varie les étapes pour ne pas vous lasser", "Je vérifie que chaque étape est faisable", "Presque prêt"]
    let i = 0
    this.timer = setInterval(() => {
      i = Math.min(i + 1, steps.length - 1)
      this.textTarget.textContent = steps[i]
      if (i === steps.length - 1) clearInterval(this.timer)
    }, 2500)
  }

  disconnect() {
    clearInterval(this.timer)
  }
}
