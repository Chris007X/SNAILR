import { Controller } from "@hotwired/stimulus"

// Un petit menu « ⋯ » (30 octobre), sur un <details> : il se referme en touchant ailleurs ou avec Échap
export default class extends Controller {
  connect() {
    this.fermerAilleurs = (event) => {
      if (this.element.open && !this.element.contains(event.target)) this.element.open = false
    }
    this.fermerEchap = (event) => {
      if (event.key !== "Escape" || !this.element.open) return
      this.element.open = false
      this.element.querySelector("summary")?.focus()
    }
    document.addEventListener("click", this.fermerAilleurs)
    document.addEventListener("keydown", this.fermerEchap)
  }

  disconnect() {
    document.removeEventListener("click", this.fermerAilleurs)
    document.removeEventListener("keydown", this.fermerEchap)
  }
}
