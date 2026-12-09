import { Controller } from "@hotwired/stimulus"

// In the installed app: when it opens or comes back to the front, ask the server if
// a link from Safari waits for it (AppHandoff), and go there.
let lastClaimAt = 0
const CLAIM_EVERY_MS = 30 * 1000

export default class extends Controller {
  static values = { url: String }

  connect() {
    if (!this.installed) return

    this.claim()
    this.onVisible = () => { if (document.visibilityState === "visible") this.claim({ force: true }) }
    document.addEventListener("visibilitychange", this.onVisible)
  }

  disconnect() {
    if (this.onVisible) document.removeEventListener("visibilitychange", this.onVisible)
  }

  async claim({ force = false } = {}) {
    if (!force && Date.now() - lastClaimAt < CLAIM_EVERY_MS) return
    lastClaimAt = Date.now()

    try {
      const response = await fetch(this.urlValue, {
        method: "POST",
        headers: {
          "Accept": "application/json",
          "X-CSRF-Token": document.querySelector("meta[name='csrf-token']")?.content
        },
        credentials: "same-origin"
      })
      if (!response.ok) return

      const { path } = await response.json()
      if (path && path !== window.location.pathname + window.location.search) window.Turbo.visit(path)
    } catch (_) {
      // Signed out or offline. Nothing waits.
    }
  }

  get installed() {
    return window.matchMedia("(display-mode: standalone)").matches || window.navigator.standalone === true
  }
}
