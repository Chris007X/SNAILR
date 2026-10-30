import { Controller } from "@hotwired/stimulus"

// Spirale : dessine la courbe et les points, puis gère l'étape en cours sous la spirale :
// « C'est fait » (US04), score en B (US16), bulle de la vue d'ensemble (US08),
// « Trop gros » (US10), « Pas aujourd'hui » (US18), intention « où et quand » (US21).
export default class extends Controller {
  static targets = [
    "container", "fill", "label",
    "actions",
    "completeButton", "shrinkButton", "shrinkFeedback",
    "postponeButton", "postponePanel", "postponeInput", "postponeConfirm", "postponeFeedback",
    "closing", "closingTitle",
    "intentionForm", "intentionPlace", "intentionAt", "intentionFeedback",
    "bubble", "overviewTrigger", "overviewStep", "status", "splitBox",
    "emailInvite", "emailInput", "emailFeedback",
    "answerForm", "answerHelp", "answerSubmit",
    "hint", "hintPosition", "actionsHolder",
    "timer", "timerTime", "timerHint", "startButton", "doneButton", "stopButton", "closingPoints",
    "closingCheck", "closingTrophee", "closingMot", "closingBilan", "closingPiste", "closingText", "closingLink",
    "closingGain", "closingRecompenses", "closingProchain",
    "helpButton", "helpPanel", "fiche", "ressources", "arrivee", "depart", "legende"
  ]
  static values = { currentId: Number, dessin: Boolean, apercu: Boolean, attente: Boolean, cle: String }

  static BUBBLE_KEY = "snailr_bulle_chemin"
  static EMAIL_KEY = "snailr_email_plus_tard"
  static TIMER_KEY = "snailr_minuteur"
  static LAST_DONE_KEY = "snailr_derniere_etape_at"
  // Le tracé de la spirale (30 octobre) : une horloge par spirale et par onglet, de l'attente du découpage à la spirale finie.
  // 2,8 s, que la spirale attende l'IA (qui répond en deux à trois secondes) ou vienne du catalogue
  static TRACE_KEY = "snailr_trace_"
  static DESSIN_MS = 2800
  // L'aperçu du parcours (30 octobre) : une fois par défi et par navigateur ; chaque étape reste allumée le temps de la lire
  static APERCU_KEY = "snailr_apercu_vu_"
  static APERCU_ETAPE_MS = 1600
  static APERCU_ARRIVEE_MS = 2800

  connect() {
    this.steps = JSON.parse(this.containerTarget.dataset.steps || "[]")
    this.renderSpiral()
    this.listenForResize()
    // L'attente du découpage (30 octobre) : la même spirale, qui se trace, sans étapes à ouvrir ni actions
    if (this.attenteValue) return
    if (this.trace) this.debutAnimation()
    this.listenForPinch()
    this.listenForModals()
    if (this.steps.some(s => s.done)) this.maybeShowBubble()
    // L'e-mail (US09) se propose à la visite suivante, jamais dans la foulée d'une étape faite
    if (this.hasEmailInviteTarget) this.emailInviteTarget.hidden = this.flag(this.constructor.EMAIL_KEY) || this.justDone() || !this.steps.some(s => s.done)
    if (this.currentIdValue) this.refreshActions(this.currentIdValue)
  }

  // --- « Je commence » (29 octobre) : un minuteur sur la durée de l'étape, gardé en mémoire locale.
  //     Chaque étape se finit par son compte rendu ; « Passer à la suite » n'arrive qu'après deux aides.

  refreshActions(stepId) {
    const step = this.step(stepId)
    if (!step || !this.hasStartButtonTarget) return
    const timed = step.kind !== "reponse" && (step.duration || 0) > 0
    const running = timed && !!this.timerStart(stepId)

    this.startButtonTarget.hidden = !timed || running
    this.stopButtonTarget.hidden = !running
    this.timerTarget.hidden = !running
    this.completeButtonTarget.hidden = (step.aides || 0) < 2
    // « C'est fait » ouvre les trois questions ; une fois ouvertes, ou sur une étape réponse, il n'a plus lieu d'être
    if (this.hasDoneButtonTarget) this.doneButtonTarget.hidden = step.kind === "reponse" || this.questionsOpen(stepId)
    ;[this.startButtonTarget, this.doneButtonTarget, this.stopButtonTarget].forEach(b => { if (b) b.dataset.stepId = stepId })

    running ? this.tick(stepId) : this.clearTick()
  }

  // Tutos et ressources (29 octobre) : de vrais liens trouvés sur le web, ouverts dans un nouvel onglet
  async showRessources(event) {
    const button = event.currentTarget
    const stepId = Number(button.dataset.stepId)
    const list = this.forStep(this.ressourcesTargets, stepId)
    if (!list) return
    button.disabled = true
    button.textContent = "Je cherche des tutos"

    const response = await fetch(`/steps/${stepId}/ressources`, { method: "POST", headers: this.headers() })
    const data = await response.json().catch(() => ({}))
    const items = (response.ok && data.ressources) || []
    list.innerHTML = items.length === 0
      ? `<li class="step-ressource-vide">Je n'ai rien trouvé pour l'instant.</li>`
      : items.map(r => {
          const url = /^https?:\/\//.test(r.url) ? r.url : "#"
          const meta = [r.site, r.duree].filter(Boolean).join(" · ")
          return `<li class="step-ressource${r.recherche ? " is-recherche" : ""}">
            <a href="${this.escape(url)}" target="_blank" rel="noopener">${this.escape(r.titre)}</a>
            <span class="step-ressource-meta">${this.escape(meta)}</span>
          </li>`
        }).join("")
    list.hidden = false
    button.hidden = true
  }

  // La fiche de l'app (29 octobre) : écrite à la demande, une fois ; l'app dit quand elle ne peut pas
  async showFiche(event) {
    const button = event.currentTarget
    const stepId = Number(button.dataset.stepId)
    const card = this.forStep(this.ficheTargets, stepId)
    if (!card) return
    const text = card.querySelector(".step-fiche-text")
    button.disabled = true
    button.textContent = "J'écris la fiche"

    const response = await fetch(`/steps/${stepId}/fiche`, { method: "POST", headers: this.headers() })
    const data = await response.json().catch(() => ({}))
    if (response.ok && data.recherche) {
      // Des applications : le nom avant le tiret, et un lien de recherche sûr plutôt qu'une adresse inventée
      text.innerHTML = data.fiche.split("\n").map(line => {
        const name = line.split(/\s[—–-]\s|\s:\s/)[0].trim()
        const url = `https://www.google.com/search?q=${encodeURIComponent(`${name} application`)}`
        return `<span class="step-fiche-line">${this.escape(line)} <a href="${url}" target="_blank" rel="noopener">Chercher</a></span>`
      }).join("")
    } else {
      text.textContent = response.ok ? data.fiche : (data.error || "Je n'ai pas pu écrire la fiche pour l'instant.")
    }
    card.hidden = false
    button.hidden = true
  }

  // « C'est fait » (29 octobre) : les trois questions de l'étape se montrent, la première prend le focus
  openQuestions(event) {
    const stepId = Number(event.currentTarget.dataset.stepId)
    const form = this.forStep(this.answerFormTargets, stepId)
    if (form) { form.hidden = false; form.querySelector("textarea")?.focus() }
    event.currentTarget.hidden = true
  }

  questionsOpen(stepId) {
    const form = this.forStep(this.answerFormTargets, stepId)
    return !!form && !form.hidden
  }

  start(event) {
    const stepId = Number(event.currentTarget.dataset.stepId)
    const step = this.step(stepId)
    this.setTimerStart(stepId, Date.now())
    this.track("etape_commencee", { etape_id: stepId, numero: step ? step.position : "", duree: step ? step.duration : "" })
    this.refreshActions(stepId)
  }

  stopTimer(event) {
    const stepId = Number(event.currentTarget.dataset.stepId)
    this.setTimerStart(stepId, null)
    this.refreshActions(stepId)
    this.hideHint()
  }

  tick(stepId) {
    this.clearTick()
    const step = this.step(stepId)
    const render = () => {
      const start = this.timerStart(stepId)
      if (!start || !step) { this.clearTick(); return }
      const left = step.duration * 60 * 1000 - (Date.now() - start)
      const shown = Math.max(left, 0)
      const m = Math.floor(shown / 60000), sec = Math.floor((shown % 60000) / 1000)
      const text = `${String(m).padStart(2, "0")}:${String(sec).padStart(2, "0")}`
      this.timerTimeTarget.textContent = text
      this.timerHintTarget.textContent = left > 0 ? "Ça tourne. Revenez quand c'est fait." : "Le temps est passé, et alors ? Finissez tranquillement."
      if (this.hasHintTarget) {
        this.hintTarget.innerHTML = `Étape <strong data-spiral-target="hintPosition">${step.position}</strong> en cours · ${text}`
        this.hintTarget.hidden = false
      }
    }
    render()
    this.timerInterval = setInterval(render, 1000)
  }

  clearTick() {
    if (this.timerInterval) { clearInterval(this.timerInterval); this.timerInterval = null }
  }

  timerStart(stepId) {
    try { return (JSON.parse(localStorage.getItem(this.constructor.TIMER_KEY) || "{}"))[stepId] || null } catch (_) { return null }
  }

  setTimerStart(stepId, at) {
    try {
      const all = JSON.parse(localStorage.getItem(this.constructor.TIMER_KEY) || "{}")
      if (at) all[stepId] = at; else delete all[stepId]
      localStorage.setItem(this.constructor.TIMER_KEY, JSON.stringify(all))
    } catch (_) {}
  }

  // Une étape vient d'être faite il y a moins de dix minutes : pas d'autre sollicitation dans la foulée
  justDone() {
    try { return Date.now() - Number(localStorage.getItem(this.constructor.LAST_DONE_KEY) || 0) < 10 * 60 * 1000 } catch (_) { return false }
  }

  // Plus d'invitation « Touchez l'étape… » (30 octobre) : la ligne sous la spirale se vide et se cache, le minuteur seul l'occupe
  hideHint() {
    if (!this.hasHintTarget) return
    this.hintTarget.textContent = ""
    this.hintTarget.hidden = true
  }

  // --- Compte léger (US09) : l'e-mail après la première étape faite, jamais avant

  maybeAskEmail() {
    if (!this.hasEmailInviteTarget || this.flag(this.constructor.EMAIL_KEY)) return
    this.emailInviteTarget.hidden = false
  }

  skipEmail() {
    this.emailInviteTarget.hidden = true
    this.setFlag(this.constructor.EMAIL_KEY)
  }

  async saveEmail(event) {
    event.preventDefault()
    const body = new FormData()
    body.append("email", this.emailInputTarget.value.trim())
    const response = await fetch("/lien", { method: "POST", headers: this.headers(), body })
    const data = await response.json().catch(() => ({}))

    const feedback = this.emailFeedbackTarget
    feedback.textContent = response.ok ? data.message : (data.error || "Indiquez un e-mail")
    feedback.hidden = false
    if (!response.ok) return

    this.setFlag(this.constructor.EMAIL_KEY)
    await this.wait(2500)
    this.emailInviteTarget.hidden = true
  }

  flag(key) {
    try { return localStorage.getItem(key) === "1" } catch (_) { return false }
  }

  setFlag(key) {
    try { localStorage.setItem(key, "1") } catch (_) {}
  }

  disconnect() {
    if (this.drawFrame) cancelAnimationFrame(this.drawFrame)
    this.apercuFini = true // on quitte la page : l'aperçu en cours s'arrête sans rien noter
    this.resizeObserver?.disconnect()
    if (this.resizeFrame) cancelAnimationFrame(this.resizeFrame)
    this.element.removeEventListener("show.bs.modal", this.onModalShow)
    this.element.removeEventListener("hidden.bs.modal", this.onModalHidden)
    const c = this.containerTarget
    c.removeEventListener("touchstart", this.onTouchStart)
    c.removeEventListener("touchmove", this.onTouchMove)
    c.removeEventListener("touchend", this.onTouchEnd)
    c.removeEventListener("wheel", this.onWheel)
  }

  // --- La spirale existante, inchangée : courbe logarithmique et un point par étape

  // La zone change de taille (fenêtre, rotation, page qui s'élargit) : le trait et les points sont recalculés ensemble.
  // Avant (30 octobre), le canvas s'étirait et les points restaient à leur ancienne place.
  listenForResize() {
    if (!("ResizeObserver" in window)) return
    this.resizeObserver = new ResizeObserver(() => {
      if (this.resizeFrame) cancelAnimationFrame(this.resizeFrame)
      this.resizeFrame = requestAnimationFrame(() => {
        this.resizeFrame = null
        const c = this.containerTarget
        const [w, h] = this.renderedSize || [0, 0]
        if (Math.abs(c.offsetWidth - w) > 1 || Math.abs(c.offsetHeight - h) > 1) this.renderSpiral()
      })
    })
    this.resizeObserver.observe(this.containerTarget)
  }

  renderSpiral() {
    const container = this.containerTarget
    // Un nouveau tracé garde les étapes allumées par l'aperçu en cours
    const allumees = [...container.querySelectorAll(".is-apercu-on, .is-apercu-vu")]
      .map(el => [Number(el.dataset.stepId), el.classList.contains("is-apercu-on") ? "is-apercu-on" : "is-apercu-vu"])
    container.querySelectorAll(".fib-point").forEach(el => el.remove())
    if (this.drawFrame) cancelAnimationFrame(this.drawFrame)

    const canvas = container.querySelector("#spiral-canvas")
    if (!canvas) return

    const W = container.offsetWidth
    const H = container.offsetHeight
    // La zone n'a pas encore de taille (page en cours de mise en place) : on réessaie à l'image suivante, vingt fois au plus
    if (W === 0 || H === 0) {
      this.renderTries = (this.renderTries || 0) + 1
      if (this.renderTries < 20) requestAnimationFrame(() => this.renderSpiral())
      return
    }
    this.renderTries = 0
    this.renderedSize = [W, H]
    canvas.width = W
    canvas.height = H

    const maxR = Math.min(W, H) * 0.47
    // La figure déborde plus à gauche (le bout, avec le grand point 1) et en haut qu'à droite et en bas :
    // le centre est décalé pour que la figure visible soit centrée dans la zone (29 octobre)
    const geo = { W, H, maxR, cx: W / 2 + 0.2 * maxR + 16, cy: H / 2 + 0.13 * maxR + 8, turns: 5, stepsCount: 2000, rotationOffset: Math.PI }
    const ctx = canvas.getContext("2d")

    // Le trait, échantillonné du centre vers l'extérieur, et sa longueur cumulée (pour placer les points et pour le dessin)
    const pathSamples = []
    for (let i = 0; i <= geo.stepsCount; i++) pathSamples.push(this.spiralPoint(geo, i, 1))
    const cumLen = [0]
    for (let i = 1; i < pathSamples.length; i++) {
      const dx = pathSamples[i].x - pathSamples[i - 1].x
      const dy = pathSamples[i].y - pathSamples[i - 1].y
      cumLen.push(cumLen[i - 1] + Math.sqrt(dx * dx + dy * dy))
    }

    const dots = this.placePoints(pathSamples, cumLen)
    allumees.forEach(([id, classe]) => this.dot(id)?.classList.add(classe))

    // Le tracé se choisit au premier dessin ; un redessin (la zone change de taille) reprend le tracé en cours au même point
    if (!this.traceChoisie) { this.traceChoisie = true; this.trace = this.choisirTrace() }
    if (this.trace) this.tracer(ctx, geo, cumLen, dots)
    else this.paintSpiral(ctx, geo, geo.stepsCount)
    if (this.attenteValue && !this.trace) container.classList.add("is-respire")
    if (!this.attenteValue) this.preparerApercu(!!this.trace)
  }

  spiralPoint(geo, i, scale) {
    const t = (i / geo.stepsCount) * geo.turns * 2 * Math.PI
    const r = geo.maxR * scale * Math.exp(-0.17 * (geo.turns * 2 * Math.PI - t))
    return { x: geo.cx + r * Math.cos(geo.rotationOffset - t), y: geo.cy + r * Math.sin(geo.rotationOffset - t) }
  }

  // Le halo et les deux traits : le principal jusqu'à l'échantillon « upto », son écho plus fin en entier, dès le début,
  // comme un guide que le trait suit en se traçant (30 octobre : l'attente et la spirale finie se dessinent pareil)
  paintSpiral(ctx, geo, upto) {
    ctx.clearRect(0, 0, geo.W, geo.H)
    const grd = ctx.createRadialGradient(geo.cx, geo.cy, 0, geo.cx, geo.cy, geo.W * 0.5)
    // Le halo et le trait suivent le thème, clair ou nuit (mode nuit, 30 octobre) : variables CSS de _themes.scss
    const theme = getComputedStyle(document.documentElement)
    const halo = theme.getPropertyValue("--spirale-halo").trim() || "rgba(255,255,255,0.35)"
    const trait = theme.getPropertyValue("--spirale-trait").trim() || "95, 155, 22"
    grd.addColorStop(0, halo)
    grd.addColorStop(1, "rgba(255,255,255,0)")
    ctx.fillStyle = grd
    ctx.fillRect(0, 0, geo.W, geo.H)

    ;[[1, 0.35, 1.2, upto], [0.85, 0.12, 0.6, geo.stepsCount]].forEach(([scale, opacity, lineWidth, jusqua]) => {
      ctx.beginPath()
      for (let i = 0; i <= jusqua; i++) {
        const { x, y } = this.spiralPoint(geo, i, scale)
        i === 0 ? ctx.moveTo(x, y) : ctx.lineTo(x, y)
      }
      ctx.strokeStyle = `rgba(${trait}, ${opacity})`
      ctx.lineWidth = lineWidth
      ctx.stroke()
    })
  }

  // --- Le tracé (30 octobre) : une seule horloge par spirale, de l'attente du découpage jusqu'à la spirale finie.
  //     Pendant que l'IA réfléchit, pas de phrases : la spirale se trace en 2,8 s et ses cinq étapes éclosent quand le trait
  //     les atteint, puis elle respire. Quand les étapes arrivent, la spirale finie reprend le même trait au même point et à la
  //     même vitesse ; s'il était fini, l'aperçu des étapes part tout de suite. Rien ne repart du centre, rien ne saute.
  //     Un défi du catalogue se trace pareil. Une fois par spirale et par onglet ; jamais si la personne réduit les animations.

  choisirTrace() {
    const etat = this.lireTrace()
    // La spirale finie qui remplace l'attente reprend son horloge à son compte
    if (!this.attenteValue && etat?.attente) this.noterTrace(etat.fini ? { fini: true } : { debut: etat.debut })
    if (this.steps.length === 0 || etat?.fini || window.matchMedia("(prefers-reduced-motion: reduce)").matches) return null
    if (!etat && !this.attenteValue && !this.dessinValue) return null
    const debut = etat?.debut ?? Date.now()
    if (!etat) this.noterTrace(this.attenteValue ? { debut, attente: true } : { debut })
    return { t0: performance.now() - (Date.now() - debut), duree: this.constructor.DESSIN_MS }
  }

  // La part du trait tracée à l'instant « now », de 0 à 1
  fractionTracee(trace, now) {
    return this.constructor.courbe(Math.min(1, Math.max(0, (now - trace.t0) / trace.duree)))
  }

  tracer(ctx, geo, cumLen, dots) {
    const trace = this.trace
    const total = cumLen[cumLen.length - 1]
    const jusqua = (f) => {
      if (f >= 1) return geo.stepsCount
      let lo = 0, hi = cumLen.length - 1
      while (lo < hi - 1) {
        const mid = Math.floor((lo + hi) / 2)
        cumLen[mid] < f * total ? lo = mid : hi = mid
      }
      return hi
    }
    // Les points déjà atteints sont là d'emblée : après l'attente, ceux qu'on voyait ne disparaissent pas pour réapparaître
    const atteint = jusqua(this.fractionTracee(trace, performance.now()))
    dots.forEach(d => { if (Number(d.dataset.sample) > atteint) d.classList.add("is-waiting") })

    const frame = (now) => {
      const f = this.fractionTracee(trace, now)
      const upto = jusqua(f)
      this.paintSpiral(ctx, geo, upto)
      dots.forEach(d => { if (Number(d.dataset.sample) <= upto) d.classList.remove("is-waiting") })
      if (f < 1) { this.drawFrame = requestAnimationFrame(frame); return }
      this.drawFrame = null
      this.trace = null
      this.noterTrace(this.attenteValue ? { attente: true, fini: true } : { fini: true })
      // L'attente tracée en entier respire jusqu'à l'arrivée des étapes ; la spirale finie lance son aperçu, ou s'arrête là
      if (this.attenteValue) { this.containerTarget.classList.add("is-respire"); return }
      if (this.apresDessin) { const suite = this.apresDessin; this.apresDessin = null; suite() }
      else this.finAnimation()
    }
    // Une première image tout de suite : la spirale qui remplace l'attente est déjà tracée au même point
    frame(performance.now())
  }

  lireTrace() {
    try { return JSON.parse(sessionStorage.getItem(this.constructor.TRACE_KEY + this.cleValue) || "null") } catch (_) { return null }
  }

  noterTrace(etat) {
    try { sessionStorage.setItem(this.constructor.TRACE_KEY + this.cleValue, JSON.stringify(etat)) } catch (_) {}
  }

  // cubic-bezier(0.35, 0, 0.25, 1) : lent au départ, vif au milieu, doux à l'arrivée
  static courbe(x) {
    if (x <= 0) return 0
    if (x >= 1) return 1
    const bx = (t) => 3 * (1 - t) * (1 - t) * t * 0.35 + 3 * (1 - t) * t * t * 0.25 + t * t * t
    let lo = 0, hi = 1
    for (let i = 0; i < 30; i++) { const mid = (lo + hi) / 2; bx(mid) < x ? lo = mid : hi = mid }
    const t = (lo + hi) / 2
    return 3 * (1 - t) * t * t + t * t * t
  }

  placePoints(pathSamples, cumLen) {
    if (this.steps.length === 0) return []
    const container = this.containerTarget
    const totalLen = cumLen[cumLen.length - 1]
    const fractions = this.constructor.fractions(this.steps.length)

    return this.steps.map((step, i) => {
      const target = fractions[i] * totalLen

      let lo = 0, hi = cumLen.length - 1
      while (lo < hi - 1) {
        const mid = Math.floor((lo + hi) / 2)
        cumLen[mid] < target ? lo = mid : hi = mid
      }
      const { x, y } = pathSamples[hi]

      // Pas d'infobulle au survol (29 octobre) : l'étape se lit dans sa fenêtre, en touchant le point
      const dot = document.createElement("div")
      dot.className = "fib-point"
        + (step.id === this.currentIdValue ? " current" : "")
        + (step.done ? " done" : "")
      dot.dataset.stepId = step.id
      dot.dataset.sample = hi
      dot.style.left = x + "px"
      dot.style.top = y + "px"
      dot.innerHTML = `<div class="point-ring">${step.position}</div>`
      // Pendant l'attente, les points n'ouvrent rien : les étapes n'existent pas encore
      if (this.attenteValue) dot.setAttribute("aria-hidden", "true")
      else {
        dot.setAttribute("data-bs-toggle", "modal")
        dot.setAttribute("data-bs-target", `#stepModal-${step.id}`)
        dot.setAttribute("role", "button")
        dot.setAttribute("aria-label", step.mot_cle ? `Étape ${step.position} : ${step.mot_cle}` : `Étape ${step.position}`)
      }
      container.appendChild(dot)
      return dot
    })
  }

  // Où placer chaque étape sur le trait, en part de longueur depuis le centre.
  // Cinq étapes : 1 à gauche, 2 en haut, 3 en bas à droite, 4 en bas à gauche, 5 au centre (demande du 29 octobre).
  // Même table que ApplicationHelper#loading_spiral (l'écran de bienvenue).
  static fractions(n) {
    if (n === 5) return [1, 0.75, 0.5, 0.4, 0]
    return Array.from({ length: n }, (_, i) => n > 1 ? (n - 1 - i) / (n - 1) : 0.5)
  }

  // --- L'aperçu du parcours (30 octobre, premier test utilisateur : on veut voir la finalité et les étapes avant d'agir).
  //     Les étapes s'allument de 1 à 5 avec leur mot-clé, l'arrivée s'affiche, puis tout revient au 1, qui pulse en vert,
  //     et une carte propose de commencer. Toucher la spirale passe l'aperçu. Pas de rose : le rose veut dire « fait ».

  preparerApercu(dessine) {
    if (!this.apercuValue || this.apercuPrepare || this.steps.length === 0) return
    this.apercuPrepare = true
    if (this.apercuDejaVu()) return
    this.marquerApercuVu()
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) { this.finirApercu(true); return }
    this.debutAnimation()
    if (dessine) this.apresDessin = () => this.lancerApercu()
    else setTimeout(() => this.lancerApercu(), 300)
  }

  // L'animation de la spirale (tracé, aperçu des étapes, arrivée) : la jauge et son compteur s'effacent le temps qu'elle dure,
  // et reviennent en fondu à la fin (30 octobre) ; le bouton « Revoir » aussi
  debutAnimation() {
    this.enAnimation = true
    this.element.classList.add("is-anime")
  }

  finAnimation() {
    this.enAnimation = false
    this.element.classList.remove("is-anime")
  }

  // « Revoir l'animation » (30 octobre) : la spirale se retrace depuis le centre, puis les étapes s'allument de 1 à 5 et
  // l'arrivée s'affiche, comme à la première visite ; un défi pas encore commencé retrouve sa carte « Prêt pour l'étape 1 ? »
  rejouer() {
    if (this.enAnimation) return
    this.track("animation_rejouee", { etapes: this.steps.length, faites: this.steps.filter(s => s.done).length })
    if (this.hasDepartTarget) this.departTarget.hidden = true
    const doux = !window.matchMedia("(prefers-reduced-motion: reduce)").matches
    this.element.closest(".device-screen")?.scrollTo({ top: 0, behavior: doux ? "smooth" : "auto" })
    window.scrollTo({ top: 0, behavior: doux ? "smooth" : "auto" })
    this.apercuFini = false
    this.apercuRejoue = true
    this.debutAnimation()
    if (!doux) { this.finirApercu(true); return }
    this.trace = { t0: performance.now(), duree: this.constructor.DESSIN_MS }
    this.apresDessin = () => this.lancerApercu()
    this.renderSpiral()
  }

  async lancerApercu() {
    if (this.apercuFini) return
    this.element.classList.add("is-apercu")
    this.passerApercu = () => this.finirApercu(false)
    this.containerTarget.addEventListener("click", this.passerApercu)

    // Une seule légende sous la spirale, qui change d'étape en étape : au centre, les points sont trop serrés
    // pour porter chacun son mot-clé sans se chevaucher (30 octobre)
    const ordre = [...this.steps].sort((a, b) => a.position - b.position)
    let precedent = null
    for (const step of ordre) {
      if (this.apercuFini) return
      // Les points sont retrouvés par leur étape : un redessin de la spirale les remplace
      if (precedent) this.dot(precedent)?.classList.replace("is-apercu-on", "is-apercu-vu")
      precedent = step.id
      this.dot(step.id)?.classList.add("is-apercu-on")
      this.legende(`Étape ${step.position}`, step.mot_cle)
      await this.wait(this.constructor.APERCU_ETAPE_MS)
    }
    if (this.apercuFini) return
    if (this.hasLegendeTarget) this.legendeTarget.hidden = true
    if (this.hasArriveeTarget) this.arriveeTarget.hidden = false
    await this.wait(this.constructor.APERCU_ARRIVEE_MS)
    this.finirApercu(true)
  }

  // Fin de l'aperçu, entier ou passé : retour au 1, la carte « Prêt pour l'étape 1 ? »
  finirApercu(complet) {
    if (this.apercuFini) return
    this.apercuFini = true
    if (this.passerApercu) this.containerTarget.removeEventListener("click", this.passerApercu)
    this.element.classList.remove("is-apercu")
    this.containerTarget.querySelectorAll(".is-apercu-on, .is-apercu-vu").forEach(d => d.classList.remove("is-apercu-on", "is-apercu-vu"))
    if (this.hasLegendeTarget) this.legendeTarget.hidden = true
    if (this.hasArriveeTarget) this.arriveeTarget.hidden = true
    this.finAnimation()
    if (this.hasDepartTarget) {
      this.departTarget.hidden = false
      // La carte arrive sous la spirale : on la fait venir à l'écran, doucement, en ne défilant que le nécessaire
      // (au centre, le titre et le haut de la spirale passaient sous l'encoche)
      const doux = !window.matchMedia("(prefers-reduced-motion: reduce)").matches
      this.departTarget.scrollIntoView({ behavior: doux ? "smooth" : "auto", block: "nearest" })
    }
    this.track("apercu_vu", { complet: complet, etapes: this.steps.length, rejoue: !!this.apercuRejoue })
  }

  legende(numero, motCle) {
    if (!this.hasLegendeTarget) return
    const el = this.legendeTarget
    el.innerHTML = `<span class="spiral-legende-num">${this.escape(numero)}</span>` + (motCle ? ` · ${this.escape(motCle)}` : "")
    el.hidden = false
    // Relance le fondu à chaque étape
    el.classList.remove("is-nouvelle")
    void el.offsetWidth
    el.classList.add("is-nouvelle")
  }

  // « Je commence » : la fenêtre de l'étape en cours s'ouvre d'un coup, et la carte s'en va derrière elle
  commencer() {
    this.ouvrirDirectement(this.currentIdValue, () => { if (this.hasDepartTarget) this.departTarget.hidden = true })
  }

  // Ouvrir une étape sans transition (30 octobre) : la fenêtre paraît à l'image suivante, sans délai ni fondu, et dans
  // cette même image la page derrière se range (« ranger ») et remonte sur la spirale. On passe de la carte à la fenêtre
  // sans rien voir bouger entre les deux ; en se refermant, la fenêtre laisse la spirale, comme pour toute étape.
  ouvrirDirectement(stepId, ranger) {
    const modal = document.getElementById(`stepModal-${stepId}`)
    const dot = this.dot(stepId)
    if (!modal || !dot) { ranger(); return }

    const racine = document.documentElement
    racine.classList.add("ouverture-directe")
    const fin = () => racine.classList.remove("ouverture-directe")
    modal.addEventListener("shown.bs.modal", fin, { once: true })
    setTimeout(fin, 1000) // au cas où la fenêtre ne s'ouvrirait pas

    // Bootstrap affiche la fenêtre un instant après le toucher : la page se range au moment exact où elle devient visible,
    // avant que l'écran se redessine
    const guet = new MutationObserver(() => {
      if (!modal.classList.contains("show")) return
      guet.disconnect()
      ranger()
      this.remonter()
    })
    guet.observe(modal, { attributes: true, attributeFilter: ["class"] })
    dot.click()
  }

  // Le haut de la page, d'un coup : dans le cadre de téléphone c'est l'écran qui défile, sinon la page
  remonter() {
    this.element.closest(".device-screen")?.scrollTo({ top: 0, behavior: "instant" })
    window.scrollTo({ top: 0, behavior: "instant" })
  }

  apercuDejaVu() {
    try { return localStorage.getItem(this.constructor.APERCU_KEY + this.steps[0].id) === "1" } catch (_) { return false }
  }

  marquerApercuVu() {
    try { localStorage.setItem(this.constructor.APERCU_KEY + this.steps[0].id, "1") } catch (_) {}
  }

  // --- Les actions de l'étape en cours vivent dans sa fenêtre (29 octobre) : toucher son point l'ouvre,
  //     le bloc d'actions s'y glisse, et revient se parquer quand la fenêtre se ferme.

  listenForModals() {
    this.onModalShow = (e) => {
      const modal = e.target
      if (!modal.classList.contains("step-modal")) return
      if (Number(modal.dataset.stepId) !== this.currentIdValue) return
      modal.querySelector(".modal-actions-slot").appendChild(this.actionsTarget)
      this.actionsTarget.hidden = false
    }
    this.onModalHidden = (e) => {
      if (!e.target.classList.contains("step-modal")) return
      if (this.actionsTarget.closest(".modal") === e.target) this.actionsHolderTarget.appendChild(this.actionsTarget)
      this.closeHelp()
      // L'étape en cours ouverte en touchant son point plutôt que « Je commence » : la carte de départ s'en va à la fermeture
      if (this.hasDepartTarget && Number(e.target.dataset.stepId) === this.currentIdValue) this.departTarget.hidden = true
    }
    this.element.addEventListener("show.bs.modal", this.onModalShow)
    this.element.addEventListener("hidden.bs.modal", this.onModalHidden)
  }

  // « Un coup de pouce » (29 octobre) : les aides s'ouvrent d'un geste, se referment avec la fenêtre
  toggleHelp(event) {
    const panel = this.helpPanelTarget
    panel.hidden = !panel.hidden
    event.currentTarget.setAttribute("aria-expanded", String(!panel.hidden))
    if (panel.hidden) this.postponePanelTarget.hidden = true
  }

  closeHelp() {
    if (!this.hasHelpPanelTarget) return
    this.helpPanelTarget.hidden = true
    this.helpButtonTarget.setAttribute("aria-expanded", "false")
    this.postponePanelTarget.hidden = true
    this.postponeButtonTarget.setAttribute("aria-expanded", "false")
  }

  closeModalOf(element) {
    element.closest(".modal")?.querySelector("[data-bs-dismiss]")?.click()
  }

  // --- « C'est fait » (US04) : jauge en 600 ms, point suivant en 800 ms, clôture, puis retours

  async complete(event) {
    const button = event.currentTarget
    const stepId = Number(button.dataset.stepId)
    button.disabled = true

    const response = await fetch(`/steps/${stepId}/mark_step_as_done`, {
      method: "PATCH",
      headers: this.headers()
    })

    if (!response.ok) { button.disabled = false; return }

    const data = await response.json()
    this.setTimerStart(stepId, null)
    this.clearTick()
    try { localStorage.setItem(this.constructor.LAST_DONE_KEY, String(Date.now())) } catch (_) {}
    // La fenêtre se ferme : la jauge, le point suivant et la clôture se voient sur la spirale
    this.closeModalOf(button)
    await this.afterCompletion(data, stepId)
    button.disabled = false
  }

  // --- Répondre à une étape (US24) : un envoi, une aide ou l'étape faite

  async sendAnswer(event) {
    event.preventDefault()
    const form = event.currentTarget
    const stepId = Number(form.dataset.stepId)
    const submit = this.forStep(this.answerSubmitTargets, stepId)
    const help = this.forStep(this.answerHelpTargets, stepId)

    if (submit) submit.disabled = true
    if (help) { help.textContent = "Je lis votre réponse"; help.hidden = false }

    const response = await fetch(`/steps/${stepId}/reponse`, { method: "POST", headers: this.headers(), body: new FormData(form) })
    const data = await response.json().catch(() => ({}))
    if (submit) submit.disabled = false

    if (!response.ok) {
      if (help) { help.textContent = data.error || "Je n'ai pas pu lire votre réponse"; help.hidden = false }
      if (data.skip) this.showSkip(stepId)
      return
    }

    if (data.accepted) {
      // Le mot de l'app (29 octobre) : une phrase qui reprend ce que la personne a fait, puis la fête sur la spirale
      if (help) { help.textContent = [data.note, data.mot || "C'est noté."].filter(Boolean).join(" "); help.hidden = false }
      form.querySelectorAll("textarea, input").forEach(t => { t.readOnly = true })
      form.querySelector(".intention-actions")?.remove()
      if (data.apres_coup) { this.afterLateProof(help, data); return }
      // Comme « Passer à la suite » : le minuteur s'arrête, et rien d'autre n'est demandé dans la foulée
      this.setTimerStart(stepId, null)
      this.clearTick()
      try { localStorage.setItem(this.constructor.LAST_DONE_KEY, String(Date.now())) } catch (_) {}
      form.closest(".modal")?.querySelector("[data-bs-dismiss]")?.click()
      await this.afterCompletion(data, stepId)
      return
    }

    // Une aide, jamais un refus : le texte de la personne reste dans les champs
    if (help) { help.textContent = data.aide; help.hidden = false }
    const step = this.step(stepId)
    if (step) { step.aides = data.aides; step.essais = (step.essais || 0) + 1 }
    if (data.skip) this.showSkip(stepId)
    if (step && step.essais >= 3 && submit) submit.hidden = true
  }

  // « Passer à la suite » après deux aides : l'utilisateur garde la main, c'est un « C'est fait »
  showSkip(stepId) {
    const form = this.forStep(this.answerFormTargets, stepId)
    const skip = form?.querySelector(".answer-skip")
    if (skip) skip.hidden = false
    if (stepId === this.currentIdValue) { this.completeButtonTarget.hidden = false; this.completeButtonTarget.textContent = "Passer à la suite" }
  }

  skipAnswer(event) {
    const stepId = Number(event.currentTarget.dataset.stepId)
    this.completeButtonTarget.dataset.stepId = stepId
    this.completeButtonTarget.click()
  }

  // Un compte rendu ajouté après coup sur une étape passée : la spirale ne bouge pas, le cadeau peut se débloquer
  afterLateProof(help, data) {
    if (!help || !data.cadeau) return
    const c = data.cadeau
    const note = c.debloque
      ? `${this.escape(`Cadeau ${c.nom} débloqué : ${c.intitule}.`)} <a class="spiral-closing-link" href="${this.escape(c.url)}">Voir mon code</a>`
      : this.escape(`Encore ${c.a_raconter} étape${c.a_raconter > 1 ? "s" : ""} à raconter pour le cadeau ${c.nom}.`)
    help.innerHTML = `${this.escape(help.textContent)}<br>${note}`
  }

  async afterCompletion(data, stepId) {
    const reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches
    const doneStep = this.step(stepId)

    // 1. La jauge se remplit (600 ms)
    this.fillTarget.style.width = `${data.progress}%`
    this.labelTarget.textContent = `${data.done_count} sur ${data.total_count} étapes`
    await this.wait(reduced ? 0 : 600)

    // 2. L'étape suivante devient la plus grande (800 ms)
    this.markDone(stepId)
    this.setCurrent(data.next_step_id)
    await this.wait(reduced ? 0 : 800)

    // 3. La fête (29 octobre) : la carte de clôture avec le mot de l'app et une piste ;
    //    un défi terminé a son trophée, son parcours, et le cadeau de sa marque s'il est prouvé
    const completed = !!data.completed && !data.parent_done
    if (this.hasClosingTitleTarget) this.closingTitleTarget.textContent = completed ? "Défi terminé." : (doneStep ? `Étape ${doneStep.position} faite.` : "Étape faite.")
    if (this.hasClosingCheckTarget) this.closingCheckTarget.textContent = completed ? (data.trophee_emoji || "🏆") : "✓"
    this.setClosingLine("closingTrophee", completed ? (data.trophee || "Trophée Défi") : "")
    // Les points de l'étape, ce qu'elle a rapporté (un badge, un palier franchi) et le palier suivant (29 octobre)
    const score = data.score
    this.setClosingLine("closingGain", score ? `+${score.gagnes} points` : "")
    if (this.hasClosingRecompensesTarget) {
      const items = (score && score.recompenses) || []
      this.closingRecompensesTarget.innerHTML = items.map(r => `<li>${this.escape(r)}</li>`).join("")
      this.closingRecompensesTarget.hidden = items.length === 0
    }
    this.setClosingLine("closingProchain", score
      ? `Total : ${score.total} points${score.prochain ? ` · plus que ${score.prochain.reste} avant « ${score.prochain.nom} »` : ""}`
      : "")
    // À la fin du défi, le parcours reprend déjà le mot de la dernière étape
    this.setClosingLine("closingMot", completed ? "" : (data.mot || ""))
    this.setClosingLine("closingBilan", completed ? (data.bilan || "") : "")
    this.setClosingLine("closingPiste", data.piste ? `Une piste : ${data.piste}` : "")
    this.setClosingLine("closingText", (completed || data.mot) ? "" : "Rien d'autre à faire aujourd'hui.")
    if (this.hasClosingLinkTarget) this.closingLinkTarget.hidden = !completed
    // Pas de monnaie affichée : sur un défi soutenu, la carte dit ce qu'il reste avant le cadeau, qu'il est débloqué, ou ce qu'il attend
    if (this.hasClosingPointsTarget) {
      let note = ""
      const c = data.cadeau
      if (c && !completed) {
        const reste = (data.total_count || 0) - (data.done_count || 0)
        note = this.escape(`Plus que ${reste} étape${reste > 1 ? "s" : ""} avant le cadeau ${c.nom}`)
      } else if (c && c.debloque) {
        note = `${this.escape(`Cadeau ${c.nom} débloqué : ${c.intitule}`)}<br><a class="spiral-closing-link" href="${this.escape(c.url)}">Voir mon code</a>`
      } else if (c) {
        note = this.escape(`Le cadeau ${c.nom} attend ${c.a_raconter} compte${c.a_raconter > 1 ? "s" : ""} rendu${c.a_raconter > 1 ? "s" : ""} : touchez une étape passée pour la raconter`)
      }
      this.closingPointsTarget.innerHTML = note
      this.closingPointsTarget.hidden = !note
    }
    this.closingTarget.classList.toggle("is-trophee", completed)
    this.closingTarget.hidden = false
    this.closingTarget.classList.remove("is-celebrating")
    void this.closingTarget.offsetWidth
    this.closingTarget.classList.add("is-celebrating")
    // La carte arrive sous la spirale : on l'amène en vue, son haut en haut de l'écran (29 octobre)
    this.closingTarget.scrollIntoView({ behavior: reduced ? "auto" : "smooth", block: "start" })
    await this.wait(reduced ? 0 : (completed ? 3200 : 1800))

    // 4. Puis « Où et quand » (US21). La bulle « Voir tout le chemin » vient après, l'e-mail à la visite suivante.
    if (data.next_step_id) this.askIntention(data.next_step_id)
    else this.maybeShowBubble()

    // 4. Dernière sous-étape faite : l'étape parente est faite, retour à la spirale (US11)
    if (data.parent_done && data.parent_url) {
      await this.wait(reduced ? 0 : 1500)
      window.Turbo ? window.Turbo.visit(data.parent_url) : (window.location.href = data.parent_url)
    }
  }

  // Une ligne de la carte de clôture : le texte, ou rien
  setClosingLine(name, text) {
    if (!this[`has${name.charAt(0).toUpperCase()}${name.slice(1)}Target`]) return
    const el = this[`${name}Target`]
    el.textContent = text || ""
    el.hidden = !text
  }

  markDone(stepId) {
    const step = this.step(stepId)
    if (step) step.done = true

    const dot = this.dot(stepId)
    dot?.classList.remove("current")
    dot?.classList.add("done")

    const status = this.statusFor(stepId)
    if (status) status.textContent = "Terminée"
    this.setOverviewState(stepId, "faite", "is-done")
  }

  setCurrent(stepId) {
    this.currentIdValue = stepId || 0
    if (!stepId) {
      this.actionsTarget.hidden = true
      if (this.hasHintTarget) this.hintTarget.hidden = true
      return
    }

    const step = this.step(stepId)
    this.dot(stepId)?.classList.add("current")

    const status = this.statusFor(stepId)
    if (status) status.textContent = "En cours"
    this.setOverviewState(stepId, "en cours", "is-current")

    // Les boutons passent à l'étape suivante ; la ligne du minuteur se vide
    this.hideHint()
    ;[this.completeButtonTarget, this.shrinkButtonTarget, this.postponeButtonTarget].forEach(b => { b.dataset.stepId = stepId })

    // Les questions de l'étape (29 octobre) attendent « C'est fait » ; une étape réponse ou déjà entamée les montre tout de suite.
    // « Passer à la suite » n'arrive qu'après deux aides.
    const form = this.forStep(this.answerFormTargets, stepId)
    if (form && step && (step.kind === "reponse" || (step.essais || 0) > 0)) form.hidden = false
    this.completeButtonTarget.textContent = "Passer à la suite"
    this.completeButtonTarget.hidden = !step || (step.aides || 0) < 2

    // Le bouton « Redécouper » vise l'étape précédente : il revient au prochain chargement
    if (this.hasSplitBoxTarget) this.splitBoxTarget.hidden = true
    this.closeHelp()
    this.shrinkFeedbackTarget.hidden = true
    this.actionsTarget.hidden = false
    this.refreshActions(stepId)
  }

  setOverviewState(stepId, state, className) {
    const item = this.overviewStepTargets.find(el => Number(el.dataset.stepId) === stepId)
    if (!item) return
    item.classList.remove("is-current")
    item.classList.add(className)
    const label = item.querySelector("[data-overview-state]")
    if (label) label.textContent = state
  }

  // --- « Trop gros » (US10) : une étape plus petite s'insère avant celle-ci, puis la page se recharge

  async shrink(event) {
    const button = event.currentTarget
    const stepId = Number(button.dataset.stepId)
    const feedback = this.shrinkFeedbackTarget

    button.disabled = true
    this.completeButtonTarget.disabled = true
    feedback.textContent = "Je cherche une étape plus petite"
    feedback.hidden = false

    const response = await fetch(`/steps/${stepId}/shrink`, { method: "POST", headers: this.headers() })

    if (response.ok) {
      window.Turbo ? window.Turbo.visit(window.location.href, { action: "replace" }) : window.location.reload()
      return
    }

    const data = await response.json().catch(() => ({}))
    feedback.textContent = data.error || "Je n'ai pas trouvé plus petit. Essayez cette étape telle quelle."
    button.disabled = false
    this.completeButtonTarget.disabled = false
  }

  // --- « Pas aujourd'hui » (US18) : trois créneaux, aucun compteur, la progression ne bouge pas

  togglePostpone(event) {
    const panel = this.postponePanelTarget
    panel.hidden = !panel.hidden
    event.currentTarget.setAttribute("aria-expanded", String(!panel.hidden))

    const input = this.postponeInputTarget
    if (!input.dataset.bound) {
      input.dataset.bound = "1"
      input.addEventListener("input", () => { this.postponeConfirmTarget.hidden = input.value === "" })
    }
  }

  async postpone(event) {
    const slot = event.currentTarget.dataset.slot
    const stepId = Number(this.postponeButtonTarget.dataset.stepId)

    const body = new FormData()
    body.append("slot", slot)
    if (slot === "je_choisis") body.append("at", this.postponeInputTarget.value)

    const response = await fetch(`/steps/${stepId}/postpone`, { method: "POST", headers: this.headers(), body })
    const data = await response.json().catch(() => ({}))

    if (!response.ok) {
      this.postponeFeedbackTarget.textContent = data.error || "Choisissez un moment à venir"
      this.postponeFeedbackTarget.hidden = false
      return
    }

    const info = `Reviendra ${data.label}`
    const step = this.step(stepId)
    if (step) step.info = info
    this.showInfo(stepId, info)
    this.postponeFeedbackTarget.hidden = true
    this.postponePanelTarget.hidden = true
    this.postponeButtonTarget.setAttribute("aria-expanded", "false")
  }

  // La ligne « Reviendra … · lieu » de la fenêtre d'une étape
  showInfo(stepId, info) {
    const line = this.element.querySelector(`.postpone-info[data-step-id="${stepId}"]`)
    if (!line) return
    line.textContent = info
    line.hidden = !info
  }

  // --- Intention « où et quand » (US21) : deux champs facultatifs, « Plus tard » pour passer

  askIntention(stepId) {
    if (!this.hasIntentionFormTarget) return
    this.intentionStepId = stepId
    this.intentionPlaceTarget.value = ""
    this.intentionAtTarget.value = ""
    this.intentionFeedbackTarget.hidden = true
    this.intentionFormTarget.hidden = false
  }

  skipIntention() {
    this.intentionFormTarget.hidden = true
    this.maybeShowBubble()
  }

  // « Maintenant, c'est parti » (30 octobre) : pas de lieu ni de moment, la fenêtre de l'étape suivante s'ouvre tout de suite,
  // comme en touchant son point. Pas de bulle « Voir tout le chemin » par-dessus.
  maintenant() {
    this.track("intention_maintenant", { etape_id: this.intentionStepId })
    // Comme « Je commence » : la fenêtre s'ouvre d'un coup, le formulaire s'en va derrière elle
    this.ouvrirDirectement(this.intentionStepId, () => { this.intentionFormTarget.hidden = true })
  }

  async saveIntention(event) {
    event.preventDefault()
    const place = this.intentionPlaceTarget.value.trim()
    const at = this.intentionAtTarget.value
    if (!place && !at) { this.skipIntention(); return }

    const body = new FormData()
    body.append("place", place)
    body.append("at", at)
    const response = await fetch(`/steps/${this.intentionStepId}/intention`, { method: "POST", headers: this.headers(), body })
    const data = await response.json().catch(() => ({}))

    const feedback = this.intentionFeedbackTarget
    feedback.hidden = false
    if (!response.ok) { feedback.textContent = data.error || "Choisissez un moment à venir"; return }

    feedback.textContent = ["C'est noté", data.label ? `pour ${data.label}` : null, data.place ? `(${data.place})` : null]
      .filter(Boolean).join(" ") + "."
    const info = [data.label ? `Reviendra ${data.label}` : null, data.place].filter(Boolean).join(" · ")
    const step = this.step(this.intentionStepId)
    if (step) step.info = info
    this.showInfo(this.intentionStepId, info)
    await this.wait(1500)
    this.intentionFormTarget.hidden = true
    this.maybeShowBubble()
  }

  // --- Vue d'ensemble (US08) : bouton, pincement, bulle une seule fois

  listenForPinch() {
    const distance = (touches) => Math.hypot(
      touches[0].clientX - touches[1].clientX, touches[0].clientY - touches[1].clientY
    )
    this.onTouchStart = (e) => { if (e.touches.length === 2) this.pinchStart = distance(e.touches) }
    this.onTouchMove = (e) => {
      if (e.touches.length !== 2 || !this.pinchStart) return
      if (distance(e.touches) < this.pinchStart * 0.8) {
        this.pinchStart = null
        this.openOverview({ trigger: "pincement" })
      }
    }
    this.onTouchEnd = () => { this.pinchStart = null }
    this.onWheel = (e) => {
      if (!e.ctrlKey || e.deltaY <= 0) return
      e.preventDefault()
      if (this.wheelLock) return
      this.wheelLock = setTimeout(() => { this.wheelLock = null }, 1000)
      this.openOverview({ trigger: "pincement" })
    }

    const c = this.containerTarget
    c.addEventListener("touchstart", this.onTouchStart, { passive: true })
    c.addEventListener("touchmove", this.onTouchMove, { passive: true })
    c.addEventListener("touchend", this.onTouchEnd, { passive: true })
    c.addEventListener("wheel", this.onWheel, { passive: false })
  }

  openOverview(event) {
    const trigger = event?.trigger || "bouton"
    if (trigger === "pincement") this.overviewTriggerTarget.click()
    this.closeBubble()
    this.track("vue_ensemble", { declencheur: trigger })
  }

  maybeShowBubble() {
    if (!this.hasBubbleTarget || this.bubbleSeen()) return
    this.bubbleTarget.hidden = false
  }

  closeBubble() {
    if (!this.hasBubbleTarget) return
    this.bubbleTarget.hidden = true
    try { localStorage.setItem(this.constructor.BUBBLE_KEY, "1") } catch (_) {}
  }

  bubbleSeen() {
    try { return localStorage.getItem(this.constructor.BUBBLE_KEY) === "1" } catch (_) { return true }
  }

  // --- Outils

  track(name, properties) {
    const body = new FormData()
    body.append("name", name)
    Object.entries(properties).forEach(([k, v]) => body.append(`properties[${k}]`, v))
    fetch("/events", { method: "POST", headers: { "X-CSRF-Token": this.csrf() }, body }).catch(() => {})
  }

  headers() {
    return { "X-CSRF-Token": this.csrf(), "Accept": "application/json" }
  }

  csrf() {
    return document.querySelector("meta[name=csrf-token]").content
  }

  step(stepId) {
    return this.steps.find(s => s.id === stepId)
  }

  forStep(targets, stepId) {
    return targets.find(el => Number(el.dataset.stepId) === stepId)
  }

  dot(stepId) {
    return this.containerTarget.querySelector(`.fib-point[data-step-id="${stepId}"]`)
  }

  statusFor(stepId) {
    return this.statusTargets.find(el => Number(el.dataset.stepId) === stepId)
  }

  escape(text) {
    return String(text).replace(/[&<>"']/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]))
  }

  wait(ms) {
    return new Promise(resolve => setTimeout(resolve, ms))
  }
}
