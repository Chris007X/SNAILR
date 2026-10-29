import { Controller } from "@hotwired/stimulus"

// Le défilement (29 octobre) : « is-scrolled » sur l'écran dès qu'il a défilé, pour l'ombre fine sous le titre de page.
// Sur un téléphone c'est la page qui défile ; dans le cadre sur ordinateur, c'est l'écran du téléphone dessiné.
export default class extends Controller {
  connect() {
    this.onScroll = () => {
      const y = this.element.scrollHeight > this.element.clientHeight && getComputedStyle(this.element).overflowY !== "visible"
        ? this.element.scrollTop
        : window.scrollY
      this.element.classList.toggle("is-scrolled", y > 2)
    }
    this.element.addEventListener("scroll", this.onScroll, { passive: true })
    window.addEventListener("scroll", this.onScroll, { passive: true })
    this.onScroll()
  }

  disconnect() {
    this.element.removeEventListener("scroll", this.onScroll)
    window.removeEventListener("scroll", this.onScroll)
  }
}
