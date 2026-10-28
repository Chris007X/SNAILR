import { Controller } from "@hotwired/stimulus"

// Spirale : dessine la courbe et les points, puis gère « C'est fait » (US04) :
// jauge en 600 ms, mise en avant de l'étape suivante en 800 ms, message de clôture.
export default class extends Controller {
  static targets = ["container", "fill", "label", "closing", "completeButton", "status",
                    "score", "scoreTier", "scorePoints", "badges",
                    "bubble", "overviewTrigger", "overviewStep",
                    "shrinkButton", "shrinkFeedback",
                    "postponeButton", "postponePanel", "postponeInput", "postponeConfirm", "postponeInfo",
                    "intentionForm", "intentionPlace", "intentionAt", "intentionFeedback"]
  static values = { currentId: Number }

  static BUBBLE_KEY = "snailr_bulle_chemin"

  connect() {
    this.steps = JSON.parse(this.containerTarget.dataset.steps || "[]")
    this.renderSpiral()
    this.listenForPinch()
    if (this.steps.some(s => s.done)) this.maybeShowBubble()
  }

  disconnect() {
    const c = this.containerTarget
    c.removeEventListener("touchstart", this.onTouchStart)
    c.removeEventListener("touchmove", this.onTouchMove)
    c.removeEventListener("touchend", this.onTouchEnd)
    c.removeEventListener("wheel", this.onWheel)
  }

  // Vue d'ensemble (US08) : le pincement sur la spirale équivaut au bouton « Voir tout le chemin »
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

  // La bulle « Pincez pour voir tout le chemin » : une seule fois, après la première étape faite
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

  track(name, properties) {
    const body = new FormData()
    body.append("name", name)
    Object.entries(properties).forEach(([k, v]) => body.append(`properties[${k}]`, v))
    fetch("/events", {
      method: "POST",
      headers: { "X-CSRF-Token": document.querySelector("meta[name=csrf-token]").content },
      body
    }).catch(() => {})
  }

  renderSpiral() {
    const container = this.containerTarget
    container.querySelectorAll(".fib-point").forEach(el => el.remove())

    const canvas = container.querySelector("#spiral-canvas")
    if (!canvas) return

    const W = container.offsetWidth
    const H = container.offsetHeight
    canvas.width = W
    canvas.height = H

    const ctx = canvas.getContext("2d")
    const cx = W / 2, cy = H / 2
    const maxR = Math.min(W, H) * 0.47
    const turns = 5
    const stepsCount = 2000
    const rotationOffset = Math.PI

    const grd = ctx.createRadialGradient(cx, cy, 0, cx, cy, W * 0.5)
    grd.addColorStop(0, "rgba(140,130,114,0.08)")
    grd.addColorStop(1, "rgba(0,0,0,0)")
    ctx.fillStyle = grd
    ctx.fillRect(0, 0, W, H)

    const drawSpiral = (scale, opacity, lineWidth) => {
      ctx.beginPath()
      for (let i = 0; i <= stepsCount; i++) {
        const t = (i / stepsCount) * turns * 2 * Math.PI
        const r = maxR * scale * Math.exp(-0.17 * (turns * 2 * Math.PI - t))
        const x = cx + r * Math.cos(rotationOffset - t)
        const y = cy + r * Math.sin(rotationOffset - t)
        i === 0 ? ctx.moveTo(x, y) : ctx.lineTo(x, y)
      }
      ctx.strokeStyle = `rgba(140,130,114,${opacity})`
      ctx.lineWidth = lineWidth
      ctx.stroke()
    }

    drawSpiral(1, 0.35, 1.2)
    drawSpiral(0.85, 0.12, 0.6)

    if (this.steps.length === 0) return

    const pathSamples = []
    for (let i = 0; i <= stepsCount; i++) {
      const t = (i / stepsCount) * turns * 2 * Math.PI
      const r = maxR * Math.exp(-0.17 * (turns * 2 * Math.PI - t))
      pathSamples.push({ x: cx + r * Math.cos(rotationOffset - t), y: cy + r * Math.sin(rotationOffset - t) })
    }

    const cumLen = [0]
    for (let i = 1; i < pathSamples.length; i++) {
      const dx = pathSamples[i].x - pathSamples[i - 1].x
      const dy = pathSamples[i].y - pathSamples[i - 1].y
      cumLen.push(cumLen[i - 1] + Math.sqrt(dx * dx + dy * dy))
    }
    const totalLen = cumLen[cumLen.length - 1]
    const totalPoints = this.steps.length

    this.steps.forEach((step, i) => {
      const target = totalPoints > 1
        ? ((totalPoints - 1 - i) / (totalPoints - 1)) * totalLen
        : totalLen / 2

      let lo = 0, hi = cumLen.length - 1
      while (lo < hi - 1) {
        const mid = Math.floor((lo + hi) / 2)
        cumLen[mid] < target ? lo = mid : hi = mid
      }
      const { x, y } = pathSamples[hi]

      const dot = document.createElement("div")
      dot.className = "fib-point"
        + (step.id === this.currentIdValue ? " current" : "")
        + (step.done ? " done" : "")
      dot.dataset.stepId = step.id
      dot.style.left = x + "px"
      dot.style.top = y + "px"
      dot.setAttribute("data-bs-toggle", "modal")
      dot.setAttribute("data-bs-target", `#stepModal-${step.id}`)
      dot.innerHTML = `
        <div class="point-ring">${step.position}</div>
        <div class="point-label">${step.title}</div>
      `
      container.appendChild(dot)
    })
  }

  async complete(event) {
    const button = event.currentTarget
    const stepId = Number(button.dataset.stepId)
    button.disabled = true

    const response = await fetch(`/steps/${stepId}/mark_step_as_done`, {
      method: "PATCH",
      headers: {
        "X-CSRF-Token": document.querySelector("meta[name=csrf-token]").content,
        "Accept": "application/json"
      }
    })

    if (!response.ok) {
      button.disabled = false
      return
    }

    const data = await response.json()
    const reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches

    this.closeModal(button)

    // 1. La jauge se remplit (600 ms)
    this.fillTarget.style.width = `${data.progress}%`
    this.labelTarget.textContent = `${data.done_count} sur ${data.total_count} étapes`
    await this.wait(reduced ? 0 : 600)

    // 2. L'étape suivante devient la plus grande (800 ms)
    this.markDone(stepId)
    this.setCurrent(data.next_step_id)
    await this.wait(reduced ? 0 : 800)

    // 3. Clôture, le score en version B (US16), puis la bulle de la vue d'ensemble (US08)
    this.closingTarget.hidden = false
    if (data.score) this.updateScore(data.score)
    this.maybeShowBubble()

    // 4. Intention pour la suivante (US21)
    if (data.next_step_id) this.askIntention(data.next_step_id)
  }

  // « Où et quand ferez-vous la suivante ? » : deux champs facultatifs, « Plus tard » pour passer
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
  }

  async saveIntention(event) {
    event.preventDefault()
    const place = this.intentionPlaceTarget.value.trim()
    const at = this.intentionAtTarget.value
    if (!place && !at) { this.skipIntention(); return }

    const body = new FormData()
    body.append("place", place)
    body.append("at", at)
    const response = await fetch(`/steps/${this.intentionStepId}/intention`, {
      method: "POST",
      headers: {
        "X-CSRF-Token": document.querySelector("meta[name=csrf-token]").content,
        "Accept": "application/json"
      },
      body
    })
    const data = await response.json().catch(() => ({}))

    const feedback = this.intentionFeedbackTarget
    feedback.hidden = false
    if (!response.ok) { feedback.textContent = data.error || "Choisissez un moment à venir"; return }

    feedback.textContent = ["C'est noté", data.label ? `pour ${data.label}` : null, data.place ? `(${data.place})` : null]
      .filter(Boolean).join(" ") + "."
    const info = this.forStep(this.postponeInfoTargets, this.intentionStepId)
    if (info) {
      info.textContent = [data.label ? `Reviendra ${data.label}` : null, data.place].filter(Boolean).join(" · ")
      info.hidden = false
    }
    await this.wait(1500)
    this.intentionFormTarget.hidden = true
  }

  // Le score ne descend jamais : on ne fait que remplacer par un palier égal ou supérieur.
  updateScore(score) {
    if (!this.hasScoreTarget) return

    this.scoreTarget.dataset.tier = score.palier
    this.scoreTierTarget.textContent = score.palier_label
    this.scorePointsTarget.textContent = score.points_label

    if (score.badges.length > 0) {
      this.badgesTarget.textContent = score.badges.map(b => `Badge : ${b.toLowerCase()}`).join(" · ")
      this.badgesTarget.hidden = false
    }
  }

  // Le nombre de points s'affiche au toucher du palier.
  toggleScore() {
    const shown = this.scorePointsTarget.hidden
    this.scorePointsTarget.hidden = !shown
    this.scoreTierTarget.setAttribute("aria-expanded", String(shown))
  }

  // « Trop gros » (US10) : une étape plus petite s'insère avant celle-ci, puis la page se recharge
  async shrink(event) {
    const button = event.currentTarget
    const stepId = Number(button.dataset.stepId)
    const feedback = this.shrinkFeedbackTargets.find(el => Number(el.dataset.stepId) === stepId)
    const complete = this.buttonFor(stepId)

    button.disabled = true
    if (complete) complete.disabled = true
    if (feedback) { feedback.textContent = "Je cherche une étape plus petite"; feedback.hidden = false }

    const response = await fetch(`/steps/${stepId}/shrink`, {
      method: "POST",
      headers: {
        "X-CSRF-Token": document.querySelector("meta[name=csrf-token]").content,
        "Accept": "application/json"
      }
    })

    if (response.ok) {
      window.Turbo ? window.Turbo.visit(window.location.href, { action: "replace" }) : window.location.reload()
      return
    }

    const data = await response.json().catch(() => ({}))
    if (feedback) feedback.textContent = data.error || "Je n'ai pas trouvé plus petit. Essayez cette étape telle quelle."
    button.disabled = false
    if (complete) complete.disabled = false
  }

  // « Pas aujourd'hui » (US18) : trois créneaux, aucun compteur, la progression ne bouge pas
  togglePostpone(event) {
    const stepId = Number(event.currentTarget.dataset.stepId)
    const panel = this.forStep(this.postponePanelTargets, stepId)
    if (!panel) return
    panel.hidden = !panel.hidden
    event.currentTarget.setAttribute("aria-expanded", String(!panel.hidden))

    const input = this.forStep(this.postponeInputTargets, stepId)
    const confirm = this.forStep(this.postponeConfirmTargets, stepId)
    if (input && confirm && !input.dataset.bound) {
      input.dataset.bound = "1"
      input.addEventListener("input", () => { confirm.hidden = input.value === "" })
    }
  }

  async postpone(event) {
    const button = event.currentTarget
    const stepId = Number(button.dataset.stepId)
    const slot = button.dataset.slot
    const input = this.forStep(this.postponeInputTargets, stepId)

    const body = new FormData()
    body.append("slot", slot)
    if (slot === "je_choisis" && input) body.append("at", input.value)

    const response = await fetch(`/steps/${stepId}/postpone`, {
      method: "POST",
      headers: {
        "X-CSRF-Token": document.querySelector("meta[name=csrf-token]").content,
        "Accept": "application/json"
      },
      body
    })

    const data = await response.json().catch(() => ({}))
    const info = this.forStep(this.postponeInfoTargets, stepId)
    if (!info) return

    info.textContent = response.ok ? `Reviendra ${data.label}` : (data.error || "Choisissez un moment à venir")
    info.hidden = false
    if (!response.ok) return

    const panel = this.forStep(this.postponePanelTargets, stepId)
    if (panel) panel.hidden = true
    this.forStep(this.postponeButtonTargets, stepId)?.setAttribute("aria-expanded", "false")
    await this.wait(900)
    this.closeModal(button)
  }

  forStep(targets, stepId) {
    return targets.find(el => Number(el.dataset.stepId) === stepId)
  }

  closeModal(button) {
    button.closest(".modal")?.querySelector("[data-bs-dismiss]")?.click()
  }

  markDone(stepId) {
    const step = this.steps.find(s => s.id === stepId)
    if (step) step.done = true

    const dot = this.dot(stepId)
    dot?.classList.remove("current")
    dot?.classList.add("done")

    const status = this.statusFor(stepId)
    if (status) {
      status.className = "status-done"
      status.innerHTML = "&#10003; Terminée"
    }
    this.buttonFor(stepId)?.remove()
    this.shrinkButtonFor(stepId)?.remove()
    this.forStep(this.postponeButtonTargets, stepId)?.remove()
    this.forStep(this.postponePanelTargets, stepId)?.remove()
    this.setOverviewState(stepId, "faite", "is-done")
  }

  shrinkButtonFor(stepId) {
    return this.shrinkButtonTargets.find(el => Number(el.dataset.stepId) === stepId)
  }

  setCurrent(stepId) {
    this.currentIdValue = stepId || 0
    if (!stepId) return

    this.dot(stepId)?.classList.add("current")

    const status = this.statusFor(stepId)
    if (status) status.innerHTML = "&#9675; En cours"

    const button = this.buttonFor(stepId)
    if (button) button.hidden = false
    const shrink = this.shrinkButtonFor(stepId)
    if (shrink) shrink.hidden = false
    const postpone = this.forStep(this.postponeButtonTargets, stepId)
    if (postpone) postpone.hidden = false
    this.setOverviewState(stepId, "en cours", "is-current")
  }

  setOverviewState(stepId, state, className) {
    const item = this.overviewStepTargets.find(el => Number(el.dataset.stepId) === stepId)
    if (!item) return
    item.classList.remove("is-current")
    item.classList.add(className)
    const label = item.querySelector("[data-overview-state]")
    if (label) label.textContent = state
  }

  dot(stepId) {
    return this.containerTarget.querySelector(`.fib-point[data-step-id="${stepId}"]`)
  }

  statusFor(stepId) {
    return this.statusTargets.find(el => Number(el.dataset.stepId) === stepId)
  }

  buttonFor(stepId) {
    return this.completeButtonTargets.find(el => Number(el.dataset.stepId) === stepId)
  }

  wait(ms) {
    return new Promise(resolve => setTimeout(resolve, ms))
  }
}
