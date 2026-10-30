import { Controller } from "@hotwired/stimulus"
import Sortable from "sortablejs"

// L'ordre des défis (29 octobre) : au toucher, un appui long soulève la carte ; à la souris, on clique et on glisse.
// L'ordre est gardé, et la carte du haut devient le défi principal. Un toucher bref ou un clic sans glisser ouvre le défi.
export default class extends Controller {
  static values = { url: String }

  connect() {
    this.sortable = Sortable.create(this.element, {
      delay: 350,
      delayOnTouchOnly: true,
      touchStartThreshold: 6,
      forceFallback: true,
      fallbackTolerance: 4,
      animation: 180,
      filter: ".objective-buttons",
      preventOnFilter: false,
      ghostClass: "is-ghost",
      chosenClass: "is-lifted",
      dragClass: "is-dragging",
      onChoose: () => { if (navigator.vibrate) navigator.vibrate(12) },
      // Le calage du défilement sur les cartes gênerait le glisser : il est suspendu le temps du déplacement
      onStart: () => document.documentElement.classList.add("is-sorting"),
      onEnd: (event) => {
        document.documentElement.classList.remove("is-sorting")
        // Le lâcher ne doit pas ouvrir le défi
        this.justDragged = true
        setTimeout(() => { this.justDragged = false }, 0)
        if (event.oldIndex !== event.newIndex) this.save()
      }
    })
    this.blockClick = (event) => {
      if (!this.justDragged) return
      event.preventDefault()
      event.stopPropagation()
    }
    this.element.addEventListener("click", this.blockClick, true)
  }

  disconnect() {
    this.element.removeEventListener("click", this.blockClick, true)
    this.sortable?.destroy()
  }

  async save() {
    const body = new FormData()
    ;[...this.element.children].forEach(card => { if (card.dataset.objectiveId) body.append("ids[]", card.dataset.objectiveId) })
    const token = document.querySelector('meta[name="csrf-token"]')?.content
    const response = await fetch(this.urlValue, { method: "PATCH", headers: { "X-CSRF-Token": token, "Accept": "application/json" }, body })
    // La page se refait : la pastille du défi principal et ses points doublés suivent la nouvelle carte du haut
    if (response.ok) window.Turbo ? window.Turbo.visit(window.location.href, { action: "replace" }) : window.location.reload()
  }
}
