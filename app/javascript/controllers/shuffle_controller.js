import { Controller } from "@hotwired/stimulus"

// Steps through a fixed list of lines, one at a time: the sample questions on the
// front page. Without JavaScript the first line shows and the button stays hidden.
export default class extends Controller {
  static targets = ["item", "button"]
  static values = { items: Array }

  connect() {
    this.index = 0
    if (this.itemsValue.length > 1 && this.hasButtonTarget) this.buttonTarget.hidden = false
  }

  next() {
    this.index = (this.index + 1) % this.itemsValue.length
    this.itemTarget.textContent = this.itemsValue[this.index]
  }
}
