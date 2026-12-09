// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import "@hotwired/turbo-rails"
import "controllers"

// The service worker shows phone nudges, sets the app badge and serves the offline page.
if ("serviceWorker" in navigator) {
  navigator.serviceWorker.register("/service-worker.js", { scope: "/" }).catch(() => {})
}

// Chrome fires this once, often before Stimulus connects. Keep it for the install banner.
window.addEventListener("beforeinstallprompt", (event) => {
  event.preventDefault()
  window.mailpalsInstallPrompt = event
  window.dispatchEvent(new CustomEvent("mailpals:installable"))
})
