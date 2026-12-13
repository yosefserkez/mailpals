import { Controller } from "@hotwired/stimulus"

// The Up next card on home. After Save and next or Skip for now, the next card swaps in
// (a Turbo Frame or Stream) and its field takes the focus, so the member can keep going.
export default class extends Controller {
  static values = { focus: Boolean }

  connect() {
    if (!this.focusValue) return

    const field = this.element.querySelector("textarea, input[type=radio], input[type=checkbox], [data-photo-upload-target=picker]")
    this.element.scrollIntoView({ block: "nearest" })
    field?.focus({ preventScroll: true })
  }
}
