import { Controller } from "@hotwired/stimulus"

// A bar that sticks to the top of the screen (CSS position: sticky) and says when it's
// stuck, so it can shrink: data-stuck on the element. A zero-height sentinel sits just
// above it; once that scrolls out of view, the bar is stuck. The club name and tabs on a
// club page (layouts/club). Without JavaScript the bar still sticks, at full size.
export default class extends Controller {
  connect() {
    this.sentinel = document.createElement("div")
    this.sentinel.setAttribute("aria-hidden", "true")
    this.element.before(this.sentinel)
    this.observer = new IntersectionObserver(([entry]) => {
      this.element.toggleAttribute("data-stuck", !entry.isIntersecting)
    })
    this.observer.observe(this.sentinel)
  }

  disconnect() {
    this.observer?.disconnect()
    this.sentinel?.remove()
  }
}
