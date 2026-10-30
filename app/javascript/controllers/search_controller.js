import { Controller } from "@hotwired/stimulus"

// Barre de recherche de l'accueil (US22) : combobox accessible sur les catégories
// et les objectifs recommandés. Choisir un objectif remplit la saisie et lance le découpage.
// Sur l'accueil (30 octobre), les défis proposés se trient : plus courts, plus longs, soutenus d'abord ;
// sans tri choisi, l'ordre suggéré.
export default class extends Controller {
  static targets = ["root", "input", "results", "empty", "categorie", "source", "clear", "panel", "sort"]
  static values = { url: String }
  static TRI_KEY = "snailr_tri_propositions"

  connect() {
    this.activeIndex = -1
    this.selectedCategory = null
    this.requestId = 0
    try { this.tri = localStorage.getItem(this.constructor.TRI_KEY) || "suggeres" } catch (_) { this.tri = "suggeres" }
    if (!["courts", "longs", "soutenus"].includes(this.tri)) this.tri = "suggeres"
    // Un clic n'importe où hors de la liste et des puces referme la liste et oublie la catégorie (29 octobre)
    this.onClickOutside = (e) => {
      if (this.liste.hidden && !this.selectedCategory) return
      if (this.liste.contains(e.target) || e.target.closest(".search-categories")) return
      this.dismiss()
    }
    document.addEventListener("click", this.onClickOutside)
  }

  disconnect() {
    document.removeEventListener("click", this.onClickOutside)
  }

  // Ce qui s'ouvre et se ferme : le panneau (liste et tri) sur l'accueil, la liste seule ailleurs
  get liste() {
    return this.hasPanelTarget ? this.panelTarget : this.resultsTarget
  }

  // --- Le tri des défis proposés (30 octobre), gardé d'une visite à l'autre

  // Toucher un tri l'applique ; toucher le tri actif le retire (retour à l'ordre suggéré)
  trier(event) {
    const choisi = event.currentTarget.dataset.tri
    this.tri = this.tri === choisi ? "suggeres" : choisi
    try { localStorage.setItem(this.constructor.TRI_KEY, this.tri) } catch (_) {}
    if (this.reponse) this.render(this.reponse)
  }

  trie(objectifs) {
    const sansDuree = (o) => o.duree_min == null
    switch (this.tri) {
      case "courts": return [...objectifs].sort((a, b) => sansDuree(a) - sansDuree(b) || (a.duree_min || 0) - (b.duree_min || 0))
      case "longs": return [...objectifs].sort((a, b) => sansDuree(a) - sansDuree(b) || (b.duree_min || 0) - (a.duree_min || 0))
      case "soutenus": return [...objectifs].sort((a, b) => !!b.partenaire - !!a.partenaire)
      default: return objectifs
    }
  }

  // La barre de tri : visible dès trois défis proposés ; « Soutenus » seulement s'il y a un défi soutenu dans la liste
  renderTri(objectifs) {
    if (!this.hasSortTarget) return
    const avecSoutenus = objectifs.some(o => o.partenaire)
    if (this.tri === "soutenus" && !avecSoutenus) this.tri = "suggeres"
    this.sortTarget.hidden = objectifs.length < 3
    this.sortTarget.querySelectorAll("[data-tri]").forEach(bouton => {
      const on = bouton.dataset.tri === this.tri
      bouton.setAttribute("aria-pressed", String(on))
      bouton.classList.toggle("is-active", on)
      if (bouton.dataset.tri === "soutenus") bouton.hidden = !avecSoutenus
    })
  }

  // « 45 min », « 1 h 10 », « 2 h », en espaces insécables : un nombre ne se sépare jamais de son unité en fin de ligne
  duree(minutes) {
    if (!minutes) return ""
    if (minutes < 60) return `${minutes}\u00a0min`
    const h = Math.floor(minutes / 60), m = minutes % 60
    return m ? `${h}\u00a0h\u00a0${String(m).padStart(2, "0")}` : `${h}\u00a0h`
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

  render(reponse) {
    // La dernière réponse, gardée pour retrier sans recharger (« data » est un nom réservé de Stimulus)
    this.reponse = reponse
    const { categories } = reponse
    this.renderTri(reponse.objectifs)
    const objectifs = this.trie(reponse.objectifs)
    const items = [
      ...categories.map(c => ({ kind: "categorie", label: c.nom, slug: c.slug })),
      ...objectifs.map(o => ({
        kind: "objectif", label: o.texte, categorie: o.categorie, source: o.source, partenaire: o.partenaire,
        // La catégorie et le temps des cinq étapes (30 octobre : « 5 étapes · 1 h 15 », pas le temps d'atteindre le but).
        // Espaces insécables : la ligne ne se coupe qu'après un point médian, jamais entre « 5 » et « étapes »
        meta: [o.categorie_nom, o.duree_min ? `5\u00a0étapes\u00a0· ${this.duree(o.duree_min)}` : ""].filter(Boolean).join("\u00a0· ")
      }))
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
    this.liste.hidden = !any
    if (this.hasClearTarget) this.clearTarget.hidden = !any
    this.emptyTarget.hidden = any
    this.inputTarget.setAttribute("aria-expanded", String(any))
    this.inputTarget.removeAttribute("aria-activedescendant")
  }

  keydown(event) {
    // Échap ferme la liste sans vider le champ : le texte tapé est un défi, on ne le perd pas
    if (event.key === "Escape") { event.preventDefault(); this.dismiss(); return }
    if (this.liste.hidden && event.key !== "ArrowDown") return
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
    this.liste.hidden = true
    this.emptyTarget.hidden = true
    this.inputTarget.setAttribute("aria-expanded", "false")
    this.inputTarget.removeAttribute("aria-activedescendant")
    this.activeIndex = -1
  }

  // « Soutenu par » (29 octobre, modèle défis soutenus) : mini logo et nom de la marque, lien vers sa page
  partnerHtml(p) {
    if (!p) return ""
    return `<a class="search-partner soutien" href="${this.escape(p.url)}" aria-label="Soutenu par ${this.escape(p.nom)} : ${this.escape(p.cadeau || "")}, voir" title="Soutenu par ${this.escape(p.nom)}">`
      + `<span class="partner-logo partner-logo--mini" style="--brand: ${this.escape(p.couleur || "#5F9B16")}" aria-hidden="true">${p.picto || this.escape(p.initiale || "")}</span>`
      + `<span class="soutien-text"><span class="soutien-kicker">Soutenu par</span><span class="soutien-nom">${this.escape(p.nom)}</span></span></a>`
  }

  escape(text) {
    return String(text).replace(/[&<>"']/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]))
  }
}
