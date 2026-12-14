import { Controller } from "@hotwired/stimulus"

// The Up next card on home. After Save and next or Skip for now, the next card swaps in
// (a Turbo Frame or Stream) and its field takes the focus, so the member can keep going.
// On a phone the keyboard covers the bottom of the screen, so when the field takes the
// focus and the keyboard opens, the card scrolls to keep Save and next in view.
export default class extends Controller {
  static targets = ["actions"]
  static values = { focus: Boolean }

  connect() {
    this.keepActionsInView = this.keepActionsInView.bind(this)
    this.element.addEventListener("focusin", this.keepActionsInView)
    window.visualViewport?.addEventListener("resize", this.keepActionsInView)

    if (!this.focusValue) return

    const field = this.element.querySelector("textarea, input[type=radio], input[type=checkbox], [data-photo-upload-target=picker]")
    this.element.scrollIntoView({ block: "nearest" })
    field?.focus({ preventScroll: true })
  }

  disconnect() {
    this.element.removeEventListener("focusin", this.keepActionsInView)
    window.visualViewport?.removeEventListener("resize", this.keepActionsInView)
  }

  // Only while the member is typing in the card, and only when the buttons are hidden.
  keepActionsInView() {
    if (!this.hasActionsTarget || !this.element.contains(document.activeElement)) return
    if (document.activeElement.tagName !== "TEXTAREA") return

    requestAnimationFrame(() => {
      const viewport = window.visualViewport
      const bottom = viewport ? viewport.offsetTop + viewport.height : window.innerHeight
      if (this.actionsTarget.getBoundingClientRect().bottom > bottom) {
        this.actionsTarget.scrollIntoView({ block: "end", behavior: "smooth" })
      }
    })
  }
}
