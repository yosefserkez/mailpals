import { Controller } from "@hotwired/stimulus"

// Safari on iOS can't open the installed app. After an email link, tell the server
// where the member's app should open, then point the member at the home screen.
export default class extends Controller {
  static values = { url: String, token: String, path: String }

  async connect() {
    if (this.installed || !this.ios) return this.element.remove()

    try {
      const response = await fetch(this.urlValue, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": document.querySelector("meta[name='csrf-token']")?.content
        },
        body: JSON.stringify({ token: this.tokenValue, path: this.pathValue }),
        credentials: "same-origin"
      })
      if (response.ok) this.element.hidden = false
      else this.element.remove()
    } catch (_) {
      this.element.remove()
    }
  }

  dismiss() {
    this.element.remove()
  }

  get installed() {
    return window.matchMedia("(display-mode: standalone)").matches || window.navigator.standalone === true
  }

  get ios() {
    const ua = navigator.userAgent
    return /iPhone|iPad|iPod/.test(ua) || (/Macintosh/.test(ua) && navigator.maxTouchPoints > 1)
  }
}
