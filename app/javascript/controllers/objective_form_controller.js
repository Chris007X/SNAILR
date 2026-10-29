import { Controller } from "@hotwired/stimulus"

// Saisie de l'objectif (US01) : compteur, erreur à côté du champ, dictée par le micro de la barre.
export default class extends Controller {
  static targets = ["input", "count", "error", "voice", "voiceLabel"]

  connect() {
    this.count()
    this.setupDictation()
  }

  count() {
    this.countTarget.textContent = this.inputTarget.value.length
    if (this.inputTarget.value.trim() !== "") {
      this.errorTarget.hidden = true
      this.inputTarget.removeAttribute("aria-invalid")
    }
  }

  validate(event) {
    if (this.inputTarget.value.trim() !== "") return

    event.preventDefault()
    this.errorTarget.textContent = "Écrivez votre objectif en une phrase"
    this.errorTarget.hidden = false
    this.inputTarget.setAttribute("aria-invalid", "true")
    this.inputTarget.focus()
  }

  setupDictation() {
    const Recognition = window.SpeechRecognition || window.webkitSpeechRecognition
    if (!Recognition || !this.hasVoiceTarget) return

    this.recognition = new Recognition()
    this.recognition.lang = "fr-FR"
    this.recognition.interimResults = true
    this.recognition.continuous = false

    this.recognition.addEventListener("start", () => this.setRecording(true))
    this.recognition.addEventListener("end", () => this.setRecording(false))
    this.recognition.addEventListener("error", () => this.setRecording(false))
    this.recognition.addEventListener("result", (event) => {
      this.inputTarget.value = Array.from(event.results).map((r) => r[0].transcript).join("")
      this.inputTarget.dispatchEvent(new Event("input", { bubbles: true }))
    })

    this.voiceTarget.hidden = false
  }

  dictate() {
    if (!this.recognition) return
    this.recording ? this.recognition.stop() : this.recognition.start()
  }

  setRecording(recording) {
    this.recording = recording
    this.voiceTarget.setAttribute("aria-pressed", String(recording))
    this.voiceTarget.classList.toggle("is-recording", recording)
    const label = recording ? "Arrêter la dictée" : "Dicter mon objectif"
    this.voiceLabelTarget.textContent = label
    this.voiceTarget.setAttribute("aria-label", label)
    this.voiceTarget.title = label
    if (!recording) this.inputTarget.focus()
  }
}
