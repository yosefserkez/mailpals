import { Controller } from "@hotwired/stimulus"

// Turns a club's scrapbook pages on a sent issue: the left and right arrow keys, and a
// sideways swipe, follow the older and newer links. The links work without this.
export default class extends Controller {
  static targets = ["older", "newer"]

  keydown(event) {
    if (event.defaultPrevented || event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return
    if (event.target.closest?.("input, textarea, select, [contenteditable], dialog")) return
    if (document.querySelector("[data-modal-target=\"modal\"]:not(.hidden)")) return // a modal is open

    if (event.key === "ArrowLeft") this.turn(this.hasOlderTarget && this.olderTarget)
    if (event.key === "ArrowRight") this.turn(this.hasNewerTarget && this.newerTarget)
  }

  // A swipe on a row of photos scrolls the row; it doesn't turn the page. Stacked photos
  // don't scroll sideways, so there a swipe turns the page as usual.
  touchstart(event) {
    const strip = event.target.closest?.("[data-photo-strip]")
    const inRow = strip && !strip.closest("[data-photo-layout='stacked']")
    if (event.touches.length !== 1 || inRow) return (this.start = null)
    const touch = event.touches[0]
    this.start = { x: touch.clientX, y: touch.clientY }
  }

  // A clear sideways swipe: long enough, and much more across than down.
  touchend(event) {
    if (!this.start) return
    const touch = event.changedTouches[0]
    const dx = touch.clientX - this.start.x
    const dy = touch.clientY - this.start.y
    this.start = null
    if (Math.abs(dx) < 80 || Math.abs(dx) < Math.abs(dy) * 2) return

    if (dx < 0) this.turn(this.hasNewerTarget && this.newerTarget)
    else this.turn(this.hasOlderTarget && this.olderTarget)
  }

  turn(link) {
    if (link) link.click()
  }
}
