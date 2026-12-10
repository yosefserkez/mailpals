import { Controller } from "@hotwired/stimulus"

// Reloads a turbo-frame from urlValue on an interval. The first render comes from the
// page, so nothing loads until the first tick. Pauses while the tab is hidden and
// catches up as soon as it comes back.
export default class extends Controller {
  static values = { url: String, interval: { type: Number, default: 60000 } }

  connect() {
    this.onVisibilityChange = this.onVisibilityChange.bind(this)
    document.addEventListener("visibilitychange", this.onVisibilityChange)
    this.lastLoad = Date.now()
    if (!document.hidden) this.start()
  }

  disconnect() {
    document.removeEventListener("visibilitychange", this.onVisibilityChange)
    this.stop()
  }

  onVisibilityChange() {
    if (document.hidden) return this.stop()

    if (Date.now() - this.lastLoad >= this.intervalValue) this.load()
    this.start()
  }

  start() {
    this.stop()
    this.timer = setInterval(() => this.load(), this.intervalValue)
  }

  stop() {
    clearInterval(this.timer)
    this.timer = null
  }

  load() {
    this.lastLoad = Date.now()
    if (this.element.src) {
      this.element.reload()
    } else {
      this.element.src = this.urlValue
    }
  }
}
