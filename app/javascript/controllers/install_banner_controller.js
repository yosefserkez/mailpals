import { Controller } from "@hotwired/stimulus"

// Asks members on a phone browser to put MailPals on the home screen.
// Android and Chrome get a real install button. iOS gets the Share-sheet steps.
// "Not now" hides it for 30 days. The installed app never shows it.
const DISMISS_KEY = "mailpals:install-banner-dismissed-at"
const DISMISS_FOR_MS = 30 * 24 * 60 * 60 * 1000

export default class extends Controller {
  static targets = ["installButton", "iosSteps"]

  connect() {
    if (this.installed || this.recentlyDismissed || !this.phone) return

    this.onInstallable = () => this.showInstallButton()
    window.addEventListener("mailpals:installable", this.onInstallable)

    if (window.mailpalsInstallPrompt) {
      this.showInstallButton()
    } else if (this.ios) {
      this.iosStepsTarget.hidden = false
      this.show()
    }
  }

  disconnect() {
    if (this.onInstallable) window.removeEventListener("mailpals:installable", this.onInstallable)
  }

  async install() {
    const prompt = window.mailpalsInstallPrompt
    if (!prompt) return

    window.mailpalsInstallPrompt = null
    prompt.prompt()
    const { outcome } = await prompt.userChoice
    if (outcome === "accepted") this.element.remove()
  }

  dismiss() {
    try { localStorage.setItem(DISMISS_KEY, Date.now().toString()) } catch (_) {}
    this.element.remove()
  }

  showInstallButton() {
    this.installButtonTarget.hidden = false
    this.iosStepsTarget.hidden = true
    this.show()
  }

  show() {
    this.element.hidden = false
  }

  get installed() {
    return window.matchMedia("(display-mode: standalone)").matches || window.navigator.standalone === true
  }

  get recentlyDismissed() {
    try {
      const at = Number(localStorage.getItem(DISMISS_KEY))
      return at > 0 && Date.now() - at < DISMISS_FOR_MS
    } catch (_) {
      return false
    }
  }

  get ios() {
    const ua = navigator.userAgent
    return /iPhone|iPad|iPod/.test(ua) || (/Macintosh/.test(ua) && navigator.maxTouchPoints > 1)
  }

  get phone() {
    return this.ios || /Android|Mobi/.test(navigator.userAgent)
  }
}
