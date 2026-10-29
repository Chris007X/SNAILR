import { Controller } from "@hotwired/stimulus"

// Écran de saisie (US01) : compteur, erreur à côté du champ, dictée vocale.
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

  // Entrée envoie le formulaire, Maj+Entrée fait un retour à la ligne.
  submitOnEnter(event) {
    if (event.shiftKey) return
    event.preventDefault()
    this.element.requestSubmit()
  }

  validate(event) {
    // Un objectif tapé dans la recherche, sans être choisi dans la liste, vaut une saisie libre
    if (this.inputTarget.value.trim() === "") {
      const search = document.getElementById("objective-search")
      if (search && search.value.trim() !== "") {
        this.inputTarget.value = search.value.trim()
        this.count()
      }
    }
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
      this.count()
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
    this.voiceLabelTarget.textContent = recording ? "Arrêter la dictée" : "Dicter mon objectif"
    if (!recording) this.inputTarget.focus()
  }
}
