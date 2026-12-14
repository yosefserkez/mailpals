import { Controller } from "@hotwired/stimulus"

// Turns phone nudges (Web Push) on or off for this device.
// On iOS, push works only in the installed app, so the controls stay hidden in Safari.
// As the tip on home (tip: true), it shows only in the installed app, and only while
// nudges are still off here.
export default class extends Controller {
  static values = { publicKey: String, url: String, tip: Boolean }
  static targets = ["on", "off", "blocked", "error", "enable"]

  async connect() {
    if (!this.supported) return
    if (this.tipValue && !this.installed) return

    const subscription = await this.currentSubscription()
    if (Notification.permission === "granted" && subscription) {
      // Keep the server in step: the browser can renew the subscription on its own.
      this.save(subscription)
      if (!this.tipValue) this.render("on")
    } else if (Notification.permission === "denied") {
      if (!this.tipValue) this.render("blocked")
    } else {
      this.render("off")
    }
  }

  async enable() {
    this.errorTarget.hidden = true
    try {
      const permission = await Notification.requestPermission()
      if (permission !== "granted") return this.render(permission === "denied" ? "blocked" : "off")

      const registration = await navigator.serviceWorker.ready
      const subscription = await registration.pushManager.subscribe({
        userVisibleOnly: true,
        applicationServerKey: this.keyBytes
      })
      const response = await this.save(subscription)
      if (!response.ok) throw new Error(`HTTP ${response.status}`)
      this.render("on")
    } catch (_) {
      this.errorTarget.hidden = false
    }
  }

  async disable() {
    const subscription = await this.currentSubscription()
    if (subscription) {
      await this.request("DELETE", { endpoint: subscription.endpoint })
      await subscription.unsubscribe()
    }
    this.render("off")
  }

  render(state) {
    this.element.hidden = false
    this.element.closest("[data-tip-holder]")?.removeAttribute("hidden")
    this.onTarget.hidden = state !== "on"
    this.offTarget.hidden = state !== "off"
    this.blockedTarget.hidden = state !== "blocked"
    if (this.hasEnableTarget) this.enableTarget.hidden = state !== "off"
  }

  async currentSubscription() {
    const registration = await navigator.serviceWorker.ready
    return registration.pushManager.getSubscription()
  }

  save(subscription) {
    return this.request("POST", { push_subscription: subscription.toJSON() })
  }

  request(method, body) {
    return fetch(this.urlValue, {
      method,
      headers: {
        "Content-Type": "application/json",
        "Accept": "application/json",
        "X-CSRF-Token": document.querySelector("meta[name='csrf-token']")?.content
      },
      body: JSON.stringify(body),
      credentials: "same-origin"
    })
  }

  get installed() {
    return window.matchMedia("(display-mode: standalone)").matches || window.navigator.standalone === true
  }

  get supported() {
    return this.publicKeyValue && "serviceWorker" in navigator && "PushManager" in window && "Notification" in window
  }

  // The VAPID public key comes as URL-safe base64. pushManager wants raw bytes.
  get keyBytes() {
    const base64 = this.publicKeyValue.replace(/-/g, "+").replace(/_/g, "/")
    const padded = base64 + "=".repeat((4 - (base64.length % 4)) % 4)
    return Uint8Array.from(atob(padded), (char) => char.charCodeAt(0))
  }
}
