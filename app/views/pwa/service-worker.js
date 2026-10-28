// Service worker minimal (PWA, bonus du lot 1) : rend l'application installable.
// Aucun cache applicatif pour vendredi : les réponses viennent toujours du réseau,
// ce qui évite de servir une spirale périmée. Les notifications viendront avec US07.

self.addEventListener("install", () => self.skipWaiting())

self.addEventListener("activate", (event) => {
  event.waitUntil(self.clients.claim())
})

self.addEventListener("fetch", (event) => {
  event.respondWith(fetch(event.request))
})
