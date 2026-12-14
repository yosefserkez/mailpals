import { Controller } from "@hotwired/stimulus"

// A bar that sticks near the top of the screen (CSS position: sticky; top: …) and says
// when it's stuck: data-stuck on the element, so CSS can fade something in. A zero-height
// sentinel sits just above it; once that passes the bar's top line, the bar is stuck.
// Change only colours or opacity on data-stuck, never a size: that moves the page under
// the reader and it jumps. The club's tabs (layouts/club).
export default class extends Controller {
  connect() {
    this.sentinel = document.createElement("div")
    this.sentinel.setAttribute("aria-hidden", "true")
    this.element.before(this.sentinel)
    const top = parseFloat(getComputedStyle(this.element).top) || 0
    this.observer = new IntersectionObserver(([entry]) => {
      this.element.toggleAttribute("data-stuck", entry.boundingClientRect.top < top)
    }, { rootMargin: `${-Math.ceil(top)}px 0px 0px 0px`, threshold: [0, 1] })
    this.observer.observe(this.sentinel)
  }

  disconnect() {
    this.observer?.disconnect()
    this.sentinel?.remove()
  }
}
