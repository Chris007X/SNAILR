import { Controller } from "@hotwired/stimulus"

// Bouton Retour (29 octobre) : revient à la page d'où l'on vient quand il y en a une,
// sinon suit le lien de repli du bouton (l'accueil, l'onglet Partenaires, la spirale).
export default class extends Controller {
  go(event) {
    if (window.history.length > 1) {
      event.preventDefault()
      window.history.back()
    }
  }
}
