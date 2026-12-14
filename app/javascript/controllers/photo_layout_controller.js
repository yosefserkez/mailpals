import { Controller } from "@hotwired/stimulus"

// Row or Stack for an issue page's photos. The page switches at once (CSS keys off
// data-photo-layout). The choice is kept on this device (localStorage) and on the member
// (User#photo_layout), so it holds on every issue page and device. Whichever was set last
// wins: a choice made on this device while offline, or whose save failed, shows at once
// and goes to the server on the next page; one made on another device replaces the copy
// here.
const KEY = "mailpals.photoLayout"

export default class extends Controller {
  static targets = ["option"]
  static values = { url: String, savedAt: String }

  connect() {
    const local = this.readLocal()
    const serverAt = Date.parse(this.savedAtValue) || 0
    if (local && local.at > serverAt) {
      this.show(local.layout)
      if (!local.synced) this.save(local)
    } else if (this.savedAtValue) {
      this.writeLocal({ layout: this.element.dataset.photoLayout, at: serverAt, synced: true })
    }
  }

  choose(event) {
    const layout = event.submitter?.value
    if (!layout) return
    event.preventDefault()
    if (this.element.dataset.photoLayout === layout) return

    this.show(layout)
    const choice = { layout, at: Date.now(), synced: false }
    this.writeLocal(choice)
    this.save(choice)
  }

  show(layout) {
    this.element.dataset.photoLayout = layout
    this.optionTargets.forEach((option) => option.setAttribute("aria-pressed", String(option.value === layout)))
  }

  async save(choice) {
    if (!this.urlValue) return // signed out: this device only
    try {
      const response = await fetch(this.urlValue, {
        method: "PATCH",
        headers: {
          Accept: "application/json",
          "Content-Type": "application/json",
          "X-CSRF-Token": document.querySelector("meta[name='csrf-token']")?.content || ""
        },
        body: JSON.stringify({ photo_layout: choice.layout })
      })
      if (response.ok) this.writeLocal({ ...choice, synced: true })
    } catch (_) {
      // Kept on this device; the next page tries again.
    }
  }

  readLocal() {
    try {
      const value = JSON.parse(localStorage.getItem(KEY))
      return ["row", "stacked"].includes(value?.layout) && Number.isFinite(value.at) ? value : null
    } catch (_) {
      return null
    }
  }

  writeLocal(value) {
    try {
      localStorage.setItem(KEY, JSON.stringify(value))
    } catch (_) {
      // Private mode or full storage: the server copy still holds it.
    }
  }
}
