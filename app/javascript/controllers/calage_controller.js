import { Controller } from "@hotwired/stimulus"

// Mes défis (30 octobre) : le défilement se cale sur les cartes (voir le CSS), une carte entière juste sous le titre.
// Tout en bas, le défilement s'arrêtait avant le dernier calage et laissait voir un bout de carte sous le titre :
// un espace vide est ajouté à la fin, juste assez haut pour que la dernière position tombe elle aussi sur une carte.
export default class extends Controller {
  static targets = ["espace", "carte"]

  connect() {
    this.recaler = () => {
      clearTimeout(this.minuteur)
      this.minuteur = setTimeout(() => this.calculer(), 30)
    }
    // Tout de suite, puis à chaque changement : taille de l'écran, polices chargées, carte qui change de hauteur,
    // « Proposer un défi » qui s'ouvre ou se ferme (l'événement ne remonte pas : on écoute en capture)
    this.calculer()
    window.addEventListener("resize", this.recaler)
    window.addEventListener("load", this.recaler)
    this.element.addEventListener("toggle", this.recaler, true)
    document.fonts?.ready.then(this.recaler)
    if (window.ResizeObserver) {
      this.observateur = new ResizeObserver(this.recaler)
      this.carteTargets.forEach(carte => this.observateur.observe(carte))
    }
  }

  disconnect() {
    clearTimeout(this.minuteur)
    window.removeEventListener("resize", this.recaler)
    window.removeEventListener("load", this.recaler)
    this.element.removeEventListener("toggle", this.recaler, true)
    this.observateur?.disconnect()
  }

  calculer() {
    // Les cartes se calent sous le bandeau du titre : sa hauteur réelle (elle change avec la police et l'écran)
    const titre = this.element.querySelector(".screen-header")
    if (titre) this.element.style.setProperty("--marge-calage", `${titre.offsetHeight}px`)

    if (!this.hasEspaceTarget) return
    const espace = this.espaceTarget
    espace.style.height = "0px"

    // Sur ordinateur, c'est l'écran du téléphone dessiné qui défile ; sur un téléphone, la page
    const ecran = this.element.closest(".device-screen")
    const cadre = !!ecran && getComputedStyle(ecran).overflowY === "auto"
    const hauteurVue = cadre ? ecran.clientHeight : window.innerHeight
    const hauteurContenu = cadre ? ecran.scrollHeight : document.documentElement.scrollHeight
    const maxActuel = hauteurContenu - hauteurVue
    if (maxActuel <= 0) return

    // La position de chaque calage, dans le contenu qui défile (sans les transformations du cadre)
    const calages = this.carteTargets
      .map(carte => this.haut(carte, cadre ? ecran : null) - (parseFloat(getComputedStyle(carte).scrollMarginTop) || 0))
      .filter(position => position > maxActuel + 0.5)
      .sort((a, b) => a - b)
    if (calages.length === 0) return

    espace.style.height = `${Math.ceil(calages[0] - maxActuel)}px`
  }

  // Le haut d'un élément dans le contenu qui défile, en additionnant les décalages jusqu'à l'écran (ou jusqu'au document)
  haut(element, ecran) {
    let y = 0
    let el = element
    while (el && el !== ecran) {
      y += el.offsetTop
      el = el.offsetParent
    }
    return y
  }
}
