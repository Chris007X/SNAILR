import { Controller } from "@hotwired/stimulus"

// Barre de recherche de l'accueil (US22) : combobox accessible sur les catégories
// et les objectifs recommandés. Choisir un objectif remplit la saisie et lance le découpage.
export default class extends Controller {
  static targets = ["root", "input", "results", "empty", "categorie", "source", "clear"]
  static values = { url: String }

  connect() {
    this.activeIndex = -1
    this.selectedCategory = null
    this.requestId = 0
    // Un clic n'importe où hors de la liste et des puces referme la liste et oublie la catégorie (29 octobre)
    this.onClickOutside = (e) => {
      if (this.resultsTarget.hidden && !this.selectedCategory) return
      if (this.resultsTarget.contains(e.target) || e.target.closest(".search-categories")) return
      this.dismiss()
    }
    document.addEventListener("click", this.onClickOutside)
  }

  disconnect() {
    document.removeEventListener("click", this.onClickOutside)
  }

  async query(event) {
    // Revenir dans la barre quand une catégorie est ouverte : la liste se referme, on tape librement
    if (event && event.type === "focus" && this.selectedCategory) { this.dismiss(); return }
    const q = this.inputTarget.value.trim()
    if (q === "" && !this.selectedCategory) { this.close(); return }
    await this.load(q)
  }

  async category(event) {
    const slug = event.currentTarget.dataset.slug
    this.selectedCategory = this.selectedCategory === slug ? null : slug
    this.rootTarget.querySelectorAll(".search-categories .chip").forEach(chip => {
      const on = chip.dataset.slug === this.selectedCategory
      chip.classList.toggle("is-selected", on)
      chip.setAttribute("aria-pressed", String(on))
    })
    if (!this.selectedCategory) { this.close(); return }
    // Pas de focus forcé sur le champ : on parcourt la liste, le clavier n'a rien à faire là
    await this.load(this.inputTarget.value.trim())
  }

  async load(q) {
    const params = new URLSearchParams({ q })
    if (this.selectedCategory) params.set("categorie", this.selectedCategory)
    const id = ++this.requestId
    const response = await fetch(`${this.urlValue}?${params}`, { headers: { "Accept": "application/json" } })
    if (!response.ok || id !== this.requestId) return // une réponse en retard après une fermeture ne rouvre rien
    const data = await response.json()
    if (id !== this.requestId) return
    this.render(data)
  }

  render({ categories, objectifs }) {
    const items = [
      ...categories.map(c => ({ kind: "categorie", label: c.nom, slug: c.slug })),
      ...objectifs.map(o => ({ kind: "objectif", label: o.texte, categorie: o.categorie, meta: o.categorie_nom, source: o.source, partenaire: o.partenaire }))
    ]
    this.items = items
    this.activeIndex = -1

    this.resultsTarget.innerHTML = ""
    items.forEach((item, i) => {
      const li = document.createElement("li")
      li.id = `search-option-${i}`
      li.setAttribute("role", "option")
      li.setAttribute("aria-selected", "false")
      li.className = `search-option search-option--${item.kind}`
      li.innerHTML = item.kind === "categorie"
        ? `<span class="search-option-label">${this.escape(item.label)}</span><span class="search-option-meta">Catégorie</span>`
        : `<span class="search-option-label">${this.escape(item.label)}</span><span class="search-option-meta">${this.escape(item.meta)}</span>${this.partnerHtml(item.partenaire)}`
      li.addEventListener("mousedown", (e) => { e.preventDefault(); this.choose(i) })
      // L'icône partenaire mène à la page de la marque, sans choisir l'objectif
      const partner = li.querySelector(".search-partner")
      if (partner) partner.addEventListener("mousedown", (e) => e.stopPropagation())
      this.resultsTarget.appendChild(li)
    })

    const any = items.length > 0
    this.resultsTarget.hidden = !any
    if (this.hasClearTarget) this.clearTarget.hidden = !any
    this.emptyTarget.hidden = any
    this.inputTarget.setAttribute("aria-expanded", String(any))
    this.inputTarget.removeAttribute("aria-activedescendant")
  }

  keydown(event) {
    // Échap ferme la liste sans vider le champ : le texte tapé est un défi, on ne le perd pas
    if (event.key === "Escape") { event.preventDefault(); this.dismiss(); return }
    if (this.resultsTarget.hidden && event.key !== "ArrowDown") return
    switch (event.key) {
      case "ArrowDown": event.preventDefault(); this.move(1); break
      case "ArrowUp": event.preventDefault(); this.move(-1); break
      case "Enter": if (this.activeIndex >= 0) { event.preventDefault(); this.choose(this.activeIndex) } break
      case "Escape": event.preventDefault(); this.close(); break
    }
  }

  move(delta) {
    if (!this.items || this.items.length === 0) { this.query(); return }
    this.activeIndex = (this.activeIndex + delta + this.items.length) % this.items.length
    this.resultsTarget.querySelectorAll("[role=option]").forEach((li, i) => {
      const on = i === this.activeIndex
      li.classList.toggle("is-active", on)
      li.setAttribute("aria-selected", String(on))
      if (on) { this.inputTarget.setAttribute("aria-activedescendant", li.id); li.scrollIntoView({ block: "nearest" }) }
    })
  }

  choose(index) {
    const item = this.items[index]
    if (!item) return
    if (item.kind === "categorie") {
      this.selectedCategory = item.slug
      this.rootTarget.querySelectorAll(".search-categories .chip").forEach(chip => {
        const on = chip.dataset.slug === item.slug
        chip.classList.toggle("is-selected", on)
        chip.setAttribute("aria-pressed", String(on))
      })
      this.inputTarget.value = ""
      this.load("")
      return
    }
    // Un objectif recommandé : le champ se remplit et le découpage normal part, un seul appel
    const field = this.element.querySelector("[name='objective[title]']")
    field.value = item.label
    field.dispatchEvent(new Event("input", { bubbles: true }))
    this.categorieTarget.value = item.categorie || ""
    if (this.hasSourceTarget) this.sourceTarget.value = item.source || "app"
    this.close()
    this.element.requestSubmit()
  }

  // Fermer la liste et oublier la catégorie choisie (29 octobre)
  dismiss() {
    this.selectedCategory = null
    this.rootTarget.querySelectorAll(".search-categories .chip").forEach(chip => {
      chip.classList.remove("is-selected")
      chip.setAttribute("aria-pressed", "false")
    })
    this.close()
  }

  close() {
    this.requestId++
    if (this.hasClearTarget) this.clearTarget.hidden = true
    this.resultsTarget.hidden = true
    this.emptyTarget.hidden = true
    this.inputTarget.setAttribute("aria-expanded", "false")
    this.inputTarget.removeAttribute("aria-activedescendant")
    this.activeIndex = -1
  }

  // Marque partenaire (29 octobre) : icône et bulle « -30 % » ou cadeau, lien vers la page de la marque
  partnerHtml(p) {
    if (!p) return ""
    const icon = p.offre === "cadeau"
      ? `<span class="search-partner-icon" aria-hidden="true">🎁</span>`
      : `<svg class="search-partner-icon" aria-hidden="true" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M3 9l1.5-5h15L21 9"/><path d="M3 9v11h18V9"/><path d="M3 9a3 3 0 006 0 3 3 0 006 0 3 3 0 006 0"/><path d="M9 20v-6h6v6"/></svg>`
    return `<a class="search-partner search-partner--${this.escape(p.offre)}" href="${this.escape(p.url)}" aria-label="${this.escape(p.nom)} : ${this.escape(p.bulle)}, voir l'offre partenaire">${icon}<span class="search-partner-bubble">${this.escape(p.bulle)}</span></a>`
  }

  escape(text) {
    return String(text).replace(/[&<>"']/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]))
  }
}
