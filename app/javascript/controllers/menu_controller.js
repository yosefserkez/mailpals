import { Controller } from "@hotwired/stimulus"

// A small menu built on <details>, so it opens with a tap and works without JavaScript:
// the account menu in the top corner and the "⋯" on each club line. This closes it on a
// tap anywhere else or on Escape. pointerdown fires on iOS for taps on plain page areas,
// where click doesn't always reach the window.
export default class extends Controller {
  closeOutside({ target }) {
    if (this.element.open && !this.element.contains(target)) this.element.open = false
  }

  // Turbo keeps a copy of the page for Back. Keep it closed there.
  close() {
    this.element.open = false
  }

  closeOnEscape({ key }) {
    if (key === "Escape" && this.element.open) {
      this.element.open = false
      this.element.querySelector("summary")?.focus()
    }
  }
}
