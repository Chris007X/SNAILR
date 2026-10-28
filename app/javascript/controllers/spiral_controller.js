import { Controller } from "@hotwired/stimulus"

// Spirale (US03) : au toucher d'un carré, son intitulé s'affiche sous la spirale.
export default class extends Controller {
  static targets = ["square", "caption"]

  select(event) {
    const square = event.currentTarget
    const wasSelected = square.classList.contains("is-selected")

    this.squareTargets.forEach((s) => s.classList.remove("is-selected"))

    if (wasSelected) {
      this.captionTarget.textContent = ""
      return
    }

    square.classList.add("is-selected")
    const { position, title, duration, state } = square.dataset
    this.captionTarget.textContent = [`Étape ${position}`, title, duration, state].filter(Boolean).join(" · ")
  }
}
