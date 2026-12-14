import { Controller } from "@hotwired/stimulus"

// Offers to put MailPals on the home screen, in a phone browser: as the tip at the top of
// home until "Got it", and always in Account settings (accounts/_app). Android and Chrome get a
// real install button. iOS gets the Share-sheet steps. The installed app never shows it.

export default class extends Controller {
  static targets = ["installButton", "iosSteps"]

  connect() {
    if (this.installed || !this.phone) return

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
    if (outcome === "accepted") {
      const holder = this.element.closest("[data-tip-holder]")
      this.element.remove()
      if (holder && !holder.querySelector("[data-controller]:not([hidden])")) holder.hidden = true
    }
  }

  showInstallButton() {
    this.installButtonTarget.hidden = false
    this.iosStepsTarget.hidden = true
    this.show()
  }

  show() {
    this.element.hidden = false
    this.element.closest("[data-tip-holder]")?.removeAttribute("hidden")
  }

  get installed() {
    return window.matchMedia("(display-mode: standalone)").matches || window.navigator.standalone === true
  }

  get ios() {
    const ua = navigator.userAgent
    return /iPhone|iPad|iPod/.test(ua) || (/Macintosh/.test(ua) && navigator.maxTouchPoints > 1)
  }

  get phone() {
    return this.ios || /Android|Mobi/.test(navigator.userAgent)
  }
}
