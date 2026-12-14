import { Controller } from "@hotwired/stimulus"

// Long press a photo in the answer form, then drag it along the row to move it. Each
// photo carries a hidden order field (its blob id), so the new order is just the order of
// the row; a change event lets answer-draft autosave it. Moving a finger before the press
// lands scrolls the row as usual. With a keyboard: focus a photo, then Alt + arrow keys.
const HOLD_MS = 400
const SLOP = 8 // px a finger can drift before the press counts as a scroll
const EDGE = 48 // px from the row's edge where a drag scrolls it
const SPEED = 8 // px per frame

export default class extends Controller {
  static targets = ["item"]

  connect() {
    this.down = this.down.bind(this)
    this.move = this.move.bind(this)
    this.up = this.up.bind(this)
    this.holdTouch = this.holdTouch.bind(this)
    this.swallowClick = this.swallowClick.bind(this)
    this.noMenu = this.noMenu.bind(this)
    this.keydown = this.keydown.bind(this)
    this.element.addEventListener("pointerdown", this.down)
    this.element.addEventListener("touchmove", this.holdTouch, { passive: false })
    this.element.addEventListener("click", this.swallowClick, true)
    this.element.addEventListener("contextmenu", this.noMenu)
    this.element.addEventListener("keydown", this.keydown)
  }

  disconnect() {
    this.cancel()
    this.element.removeEventListener("pointerdown", this.down)
    this.element.removeEventListener("touchmove", this.holdTouch)
    this.element.removeEventListener("click", this.swallowClick, true)
    this.element.removeEventListener("contextmenu", this.noMenu)
    this.element.removeEventListener("keydown", this.keydown)
  }

  down(event) {
    if (event.button > 0 || this.press) return
    // The caption box, ✕, Undo and Try again keep their own taps.
    if (event.target.closest("input, textarea, label, [data-action*='removeDraft'], [data-role='retry']")) return
    const item = event.target.closest("li")
    if (!item || item.parentElement !== this.element || this.itemTargets.length < 2) return

    this.press = { item, id: event.pointerId, x: event.clientX, y: event.clientY, startX: event.clientX, startY: event.clientY }
    this.timer = setTimeout(() => this.lift(), HOLD_MS)
    window.addEventListener("pointermove", this.move)
    window.addEventListener("pointerup", this.up)
    window.addEventListener("pointercancel", this.up)
  }

  lift() {
    if (!this.press) return
    this.dragging = true
    this.before = this.order()
    this.press.item.classList.add("photo-lifted")
    this.element.classList.add("photo-sorting")
    navigator.vibrate?.(15)
    const frame = () => {
      if (!this.dragging) return
      this.autoscroll()
      this.reorder()
      this.frame = requestAnimationFrame(frame)
    }
    this.frame = requestAnimationFrame(frame)
  }

  move(event) {
    if (!this.press || event.pointerId !== this.press.id) return
    this.press.x = event.clientX
    this.press.y = event.clientY
    if (this.dragging) return event.preventDefault()
    if (Math.hypot(event.clientX - this.press.startX, event.clientY - this.press.startY) > SLOP) this.cancel()
  }

  // Once a photo is lifted the finger moves it, not the row or the page.
  holdTouch(event) {
    if (this.dragging) event.preventDefault()
  }

  up(event) {
    if (!this.press || event.pointerId !== this.press.id) return
    const dragged = this.dragging
    this.cancel()
    if (!dragged) return
    this.justDragged = true // the click that follows a drop doesn't open the viewer
    setTimeout(() => (this.justDragged = false), 400)
    this.saveIfMoved()
  }

  cancel() {
    clearTimeout(this.timer)
    cancelAnimationFrame(this.frame)
    window.removeEventListener("pointermove", this.move)
    window.removeEventListener("pointerup", this.up)
    window.removeEventListener("pointercancel", this.up)
    this.press?.item.classList.remove("photo-lifted")
    this.element.classList.remove("photo-sorting")
    this.press = null
    this.dragging = false
  }

  // The lifted photo goes before the first other photo whose middle is past the finger.
  reorder() {
    const { item, x } = this.press
    const others = this.itemTargets.filter((other) => other !== item)
    const next = others.find((other) => {
      const rect = other.getBoundingClientRect()
      return x < rect.left + rect.width / 2
    })
    if (next ? item.nextElementSibling === next : !item.nextElementSibling) return
    if (next) next.before(item)
    else this.element.append(item)
  }

  autoscroll() {
    const rect = this.element.getBoundingClientRect()
    if (this.press.x < rect.left + EDGE) this.element.scrollLeft -= SPEED
    else if (this.press.x > rect.right - EDGE) this.element.scrollLeft += SPEED
  }

  keydown(event) {
    if (!event.altKey || !["ArrowLeft", "ArrowRight"].includes(event.key)) return
    const item = event.target.closest("li")
    if (!item || item.parentElement !== this.element || event.target.matches("input, textarea")) return
    event.preventDefault()
    this.before = this.order()
    if (event.key === "ArrowLeft") item.previousElementSibling?.before(item)
    else item.nextElementSibling?.after(item)
    event.target.focus()
    item.scrollIntoView({ inline: "nearest", block: "nearest" })
    this.saveIfMoved()
  }

  saveIfMoved() {
    if (this.order() === this.before) return
    this.element.dispatchEvent(new Event("change", { bubbles: true }))
  }

  order() {
    return this.itemTargets.map((item) => item.querySelector("input[type=hidden][name$='[order][]']")?.value).join(",")
  }

  swallowClick(event) {
    if (!this.justDragged) return
    event.preventDefault()
    event.stopImmediatePropagation()
  }

  noMenu(event) {
    if (event.target.closest("li img, li button")) event.preventDefault()
  }
}
