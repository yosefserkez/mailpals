import { Controller } from "@hotwired/stimulus"

// Copies the source field's text and says so on the button for a moment ("Copied").
// Without the Clipboard API the field is selected, so a long press copies it.
export default class extends Controller {
  static targets = ["source", "button"]

  async copy() {
    const text = this.sourceTarget.value
    try {
      await navigator.clipboard.writeText(text)
      this.flash("Copied")
    } catch {
      this.sourceTarget.select()
    }
  }

  flash(label) {
    const original = this.buttonTarget.textContent
    this.buttonTarget.textContent = label
    clearTimeout(this.timer)
    this.timer = setTimeout(() => { this.buttonTarget.textContent = original }, 2000)
  }

  disconnect() {
    clearTimeout(this.timer)
  }
}
