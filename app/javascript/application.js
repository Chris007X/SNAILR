// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import "@hotwired/turbo-rails"

// Pas de barre de chargement en haut de l'écran (29 octobre) : Turbo l'injecte avec son propre style, on la repousse à jamais
Turbo.setProgressBarDelay(60 * 60 * 1000)
import "controllers"
import "@popperjs/core"
import "bootstrap"

// PWA : enregistre le service worker pour que l'application soit installable
if ("serviceWorker" in navigator) {
  navigator.serviceWorker.register("/service-worker", { scope: "/" }).catch(() => {})
}
