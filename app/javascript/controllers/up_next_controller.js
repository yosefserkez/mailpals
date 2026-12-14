import { Controller } from "@hotwired/stimulus"

// Up next on home: a deck of question cards (clubs/_up_next). The top card is the one to
// answer; the next two peek out behind it. The deck is a circle of everything the member
// has to answer, in every club, and it turns both ways. A swipe works like a deck of
// photos: the card tilts as it follows the finger and, let go far or fast enough, flies
// off the screen the way it was thrown. Swiped left, Skip for now, the pill's › and the
// right arrow key go on to the next; swiped right, the pill's ‹ and the left arrow key go
// back to the one before. Every card keeps its form in the page, just out of sight, so
// its draft keeps saving while it waits.
//
// The page holds only some of the cards (UpNext#deck). Each card knows the questions
// before and after it in the whole circle; when that one isn't next in the page, the deck
// loads again around it (the url value, with ?question=).
//
// Without JavaScript only the top card is used and Skip for now reloads home with skip[].
// With one card left, Skip for now does that here too.
//
// After Save and next the deck comes back from the server (a Turbo Stream), the card after
// the saved one on top, and its field takes the focus. On a phone the keyboard covers the
// bottom of the screen, so when the field takes the focus and the keyboard opens, the card
// scrolls to keep Save and next in view.
const PLACES = ["top", "behind-1", "behind-2"]
const TURN_MS = 320
const DRAG_START_PX = 10
// A quick flick turns the deck even when it's short (px per ms).
const FLICK_SPEED = 0.5
// Drags that start here are typing, picking or moving photos, never a turn of the deck.
const NOT_A_SWIPE = "textarea, input, select, label, summary, details, [contenteditable], [data-photo-strip], [data-controller~='photo-upload']"

export default class extends Controller {
  static targets = ["deck", "card"]
  static values = { focus: Boolean, url: String }

  connect() {
    this.index = 0
    this.keepActionsInView = this.keepActionsInView.bind(this)
    this.element.addEventListener("focusin", this.keepActionsInView)
    window.visualViewport?.addEventListener("resize", this.keepActionsInView)

    if (this.turns) {
      this.element.querySelectorAll("[data-deck-pill] button").forEach((button) => { button.hidden = false })
      this.onPointerDown = this.pointerDown.bind(this)
      this.onPointerMove = this.pointerMove.bind(this)
      this.onPointerUp = this.pointerUp.bind(this)
      this.deckTarget.addEventListener("pointerdown", this.onPointerDown)
    }

    if (!this.focusValue) return

    const field = this.topCard?.querySelector("textarea, input[type=radio], input[type=checkbox], [data-photo-upload-target=picker]")
    this.element.scrollIntoView({ block: "nearest" })
    field?.focus({ preventScroll: true })
  }

  disconnect() {
    this.element.removeEventListener("focusin", this.keepActionsInView)
    window.visualViewport?.removeEventListener("resize", this.keepActionsInView)
    this.deckTarget?.removeEventListener("pointerdown", this.onPointerDown)
    this.stopListening()
  }

  get turns() {
    return this.hasDeckTarget && this.cardTargets.length > 1
  }

  get topCard() {
    return this.cardTargets[this.index]
  }

  // Skip for now: a turn of the deck. With one card left, the form reloads home instead.
  skip(event) {
    if (!this.turns) return
    event.preventDefault()
    this.next()
  }

  next() {
    this.turn(1)
  }

  previous() {
    this.turn(-1)
  }

  // ← and → when the focus isn't in a field, the deck is on screen and nothing is open over it.
  key(event) {
    if (!this.turns || event.defaultPrevented || event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return
    if (event.key !== "ArrowLeft" && event.key !== "ArrowRight") return
    if (event.target.closest?.("input, textarea, select, [contenteditable]")) return
    if (document.querySelector("dialog[open]")) return
    const active = document.activeElement
    if (active && active !== document.body && !this.element.contains(active)) return
    const box = this.deckTarget.getBoundingClientRect()
    if (box.bottom < 0 || box.top > window.innerHeight) return

    event.preventDefault()
    this.turn(event.key === "ArrowRight" ? 1 : -1)
  }

  // Forward: the top card flies off to the left and slides in behind. Back: the one before
  // flies in from the left onto the top, or, swiped, the top card flies off to the right.
  turn(step, thrown = null) {
    const cards = this.cardTargets
    const leaving = this.topCard
    const hadFocus = leaving.contains(document.activeElement)
    const wanted = step > 0 ? leaving.dataset.nextId : leaving.dataset.previousId
    const index = (this.index + step + cards.length) % cards.length
    const animate = !window.matchMedia("(prefers-reduced-motion: reduce)").matches
    if (wanted && cards[index].dataset.questionId !== wanted) return this.load(wanted, leaving, animate && (thrown || (step > 0 ? "left" : "right")))

    this.index = index
    const arriving = this.topCard

    clearTimeout(this.landing)
    cards.forEach((card) => card.removeAttribute("data-leaving"))
    if (animate && (thrown || step > 0)) {
      leaving.style.transform = ""
      leaving.dataset.leaving = thrown || "left"
    } else if (animate) {
      arriving.dataset.dragging = ""
      arriving.dataset.leaving = "left"
      arriving.getBoundingClientRect()
      delete arriving.dataset.dragging
    }
    this.place()
    if (animate) {
      requestAnimationFrame(() => { if (step < 0) arriving.removeAttribute("data-leaving") })
      this.landing = setTimeout(() => cards.forEach((card) => card.removeAttribute("data-leaving")), TURN_MS)
    }

    if (hadFocus || document.activeElement === document.body) {
      arriving.querySelector("h2")?.focus({ preventScroll: true })
    }
  }

  // The card to turn to isn't in the page: throw the top one and load the deck around it.
  load(questionId, leaving, thrown) {
    const frame = this.element.closest("turbo-frame")
    if (!frame || !this.urlValue) return
    if (thrown) {
      leaving.style.transform = ""
      leaving.dataset.leaving = thrown
    }
    const url = new URL(this.urlValue, window.location.href)
    url.searchParams.set("question", questionId)
    frame.src = url.toString()
  }

  // Each card's place counts round from the top one. Only the top card can be used.
  place() {
    const cards = this.cardTargets
    cards.forEach((card, i) => {
      const offset = (i - this.index + cards.length) % cards.length
      card.dataset.deckPlace = PLACES[offset] || "away"
      card.inert = offset !== 0
    })
  }

  // A swipe is a clearly sideways drag on the top card. Anything else is left alone, so
  // the page still scrolls (touch-action: pan-y on the card).
  pointerDown(event) {
    if (!event.isPrimary || event.button !== 0 || this.drag) return
    const card = event.target.closest("[data-deck-card]")
    if (card !== this.topCard || event.target.closest(NOT_A_SWIPE)) return

    this.drag = { card, id: event.pointerId, x: event.clientX, y: event.clientY, dx: 0, moving: false }
    window.addEventListener("pointermove", this.onPointerMove)
    window.addEventListener("pointerup", this.onPointerUp)
    window.addEventListener("pointercancel", this.onPointerUp)
  }

  pointerMove(event) {
    const drag = this.drag
    if (!drag || event.pointerId !== drag.id) return
    const dx = event.clientX - drag.x
    const dy = event.clientY - drag.y

    if (!drag.moving) {
      if (Math.abs(dx) < DRAG_START_PX && Math.abs(dy) < DRAG_START_PX) return
      if (Math.abs(dx) < Math.abs(dy) * 1.5) return this.stopListening()
      drag.moving = true
      drag.card.dataset.dragging = ""
      this.deckTarget.dataset.revealing = ""
      window.getSelection()?.removeAllRanges()
      try { drag.card.setPointerCapture(drag.id) } catch (_) { /* the pointer is already gone */ }
    }

    event.preventDefault()
    drag.dx = dx
    drag.speed = (dx - (drag.lastDx || 0)) / Math.max(1, event.timeStamp - (drag.lastAt || event.timeStamp - 16))
    drag.lastDx = dx
    drag.lastAt = event.timeStamp
    drag.card.style.transform = `translateX(${dx}px) rotate(${dx / 18}deg)`
  }

  pointerUp(event) {
    const drag = this.drag
    if (!drag || event.pointerId !== drag.id) return
    this.stopListening()
    if (!drag.moving) return

    delete drag.card.dataset.dragging
    delete this.deckTarget.dataset.revealing
    this.swallowNextClick()
    const far = Math.min(90, drag.card.offsetWidth * 0.25)
    const flicked = Math.abs(drag.speed || 0) > FLICK_SPEED && Math.sign(drag.speed) === Math.sign(drag.dx)
    if (event.type === "pointerup" && (Math.abs(drag.dx) > far || (flicked && Math.abs(drag.dx) > 30))) {
      // Thrown left: on to the next. Thrown right: back to the one before.
      this.turn(drag.dx < 0 ? 1 : -1, drag.dx < 0 ? "left" : "right")
    } else {
      drag.card.style.transform = ""
    }
  }

  stopListening() {
    this.drag = null
    window.removeEventListener("pointermove", this.onPointerMove)
    window.removeEventListener("pointerup", this.onPointerUp)
    window.removeEventListener("pointercancel", this.onPointerUp)
  }

  // A swipe that started on a link or a button doesn't also tap it.
  swallowNextClick() {
    const swallow = (event) => {
      event.preventDefault()
      event.stopPropagation()
    }
    window.addEventListener("click", swallow, { capture: true, once: true })
    setTimeout(() => window.removeEventListener("click", swallow, { capture: true }), 0)
  }

  // Only while the member is typing in the card, and only when the buttons are hidden.
  keepActionsInView() {
    const actions = this.topCard?.querySelector("[data-up-next-actions]")
    if (!actions || !this.element.contains(document.activeElement)) return
    if (document.activeElement.tagName !== "TEXTAREA") return

    requestAnimationFrame(() => {
      const viewport = window.visualViewport
      const bottom = viewport ? viewport.offsetTop + viewport.height : window.innerHeight
      if (actions.getBoundingClientRect().bottom > bottom) {
        actions.scrollIntoView({ block: "end", behavior: "smooth" })
      }
    })
  }
}
