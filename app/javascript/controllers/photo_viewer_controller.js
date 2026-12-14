import { Controller } from "@hotwired/stimulus"

// The photo viewer (shared/_photo_viewer). A tap on a photo button (PhotosHelper#photo_button)
// opens it full screen with the photos around it: the closest [data-photo-gallery], else the
// whole page. Swipe or tap the edges to go through them, pinch or double-tap to zoom, drag
// to look around a zoomed photo, swipe down to close. All by pointer events, so it works the
// same with a finger, a pen or a mouse, and the page's own zoom is left alone.
const MAX_SCALE = 4
const DOUBLE_TAP_SCALE = 2.5
const TAP_MS = 250
const TAP_SLOP = 10

export default class extends Controller {
  static targets = ["dialog", "stage", "track", "chrome", "counter", "caption", "text", "link", "previous", "next"]

  connect() {
    this.pointers = new Map()
    this.reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches
    this.beforeCache = () => this.close()
    document.addEventListener("turbo:before-cache", this.beforeCache)
  }

  disconnect() {
    document.removeEventListener("turbo:before-cache", this.beforeCache)
  }

  open(event) {
    const button = event.currentTarget
    event.preventDefault()
    const gallery = button.closest("[data-photo-gallery]") || this.element
    const buttons = [...gallery.querySelectorAll("[data-photo-src]")].filter((each) => !this.dialogTarget.contains(each))

    this.opener = button
    this.photos = buttons.map((each) => ({ ...each.dataset }))
    this.trackTarget.replaceChildren(...this.photos.map((photo) => this.slide(photo)))
    this.chromeTarget.classList.remove("opacity-0")
    this.show(Math.max(buttons.indexOf(button), 0), false)

    document.documentElement.style.overflow = "hidden"
    this.dialogTarget.showModal()
  }

  close() {
    if (this.dialogTarget.open) this.dialogTarget.close()
  }

  // The dialog closed: by ✕, Escape, a swipe down or leaving the page.
  closed() {
    document.documentElement.style.overflow = ""
    this.trackTarget.replaceChildren()
    this.pointers.clear()
    this.opener?.focus({ preventScroll: true })
    this.opener = null
  }

  cancel() {
    // Escape: the dialog closes itself and fires close.
  }

  keydown(event) {
    if (event.key === "ArrowLeft") this.previous()
    if (event.key === "ArrowRight") this.next()
  }

  previous() {
    this.show(this.index - 1)
  }

  next() {
    this.show(this.index + 1)
  }

  // Pointers

  down(event) {
    this.stageTarget.setPointerCapture?.(event.pointerId)
    this.pointers.set(event.pointerId, { x: event.clientX, y: event.clientY })

    if (this.pointers.size === 2) return this.startPinch()
    if (this.pointers.size > 2) return

    // The mode waits for the finger to move, so a tap on a zoomed photo is still a tap.
    this.gesture = { x: event.clientX, y: event.clientY, at: event.timeStamp, mode: null, base: { ...this.zoom } }
  }

  move(event) {
    if (!this.pointers.has(event.pointerId) || !this.gesture) return
    this.pointers.set(event.pointerId, { x: event.clientX, y: event.clientY })

    if (this.gesture.mode === "pinch") return this.pinch()

    const dx = event.clientX - this.gesture.x
    const dy = event.clientY - this.gesture.y
    if (!this.gesture.mode) {
      if (Math.abs(dx) < TAP_SLOP && Math.abs(dy) < TAP_SLOP) return
      if (this.zoom.scale > 1) this.gesture.mode = "pan"
      else this.gesture.mode = Math.abs(dx) > Math.abs(dy) ? "swipe" : "dismiss"
    }

    if (this.gesture.mode === "pan") {
      this.zoom = { ...this.zoom, x: this.gesture.base.x + dx, y: this.gesture.base.y + dy }
      this.applyZoom(false)
    } else if (this.gesture.mode === "swipe") {
      const atEnd = (dx > 0 && this.index === 0) || (dx < 0 && this.index === this.photos.length - 1)
      this.moveTrack(atEnd ? dx / 3 : dx, false)
    } else if (this.gesture.mode === "dismiss") {
      const image = this.image()
      if (image) image.style.transform = `translateY(${dy}px) scale(${1 - Math.min(Math.abs(dy) / 1200, 0.3)})`
      this.chromeTarget.style.opacity = String(Math.max(0, 1 - Math.abs(dy) / 200))
    }
  }

  up(event) {
    if (!this.pointers.has(event.pointerId)) return
    const end = { x: event.clientX, y: event.clientY, at: event.timeStamp }
    this.pointers.delete(event.pointerId)
    const gesture = this.gesture
    if (!gesture) return

    if (gesture.mode === "pinch") {
      if (this.pointers.size === 1) {
        // One finger stays down: it carries on as a drag.
        const [ point ] = this.pointers.values()
        this.gesture = { ...point, at: end.at, mode: this.zoom.scale > 1 ? "pan" : "done", base: { ...this.zoom } }
      } else if (this.pointers.size === 0) {
        this.gesture = null
        this.settleZoom()
      }
      return
    }
    if (this.pointers.size > 0) return
    this.gesture = null

    const dx = end.x - gesture.x
    const dy = end.y - gesture.y
    const speed = (distance) => Math.abs(distance) / Math.max(end.at - gesture.at, 1)

    if (gesture.mode === "pan") return this.settleZoom()
    if (gesture.mode === "swipe") {
      const far = Math.abs(dx) > this.stageTarget.clientWidth * 0.18 || speed(dx) > 0.4
      return far ? this.show(this.index + (dx < 0 ? 1 : -1)) : this.moveTrack(0, true)
    }
    if (gesture.mode === "dismiss") {
      if (Math.abs(dy) > 100 || speed(dy) > 0.5) return this.close()
      const image = this.image()
      if (image) {
        this.animate(image)
        image.style.transform = ""
      }
      this.chromeTarget.style.opacity = ""
      return
    }
    if (!gesture.mode && end.at - gesture.at < 400) this.tap(end)
  }

  // A double tap zooms in on that spot or back out. A single tap on an edge goes to the
  // previous or next photo; in the middle it hides or shows the caption and buttons.
  tap(point) {
    if (this.lastTap && point.at - this.lastTap.at < TAP_MS + 100 &&
        Math.hypot(point.x - this.lastTap.x, point.y - this.lastTap.y) < 40) {
      clearTimeout(this.tapTimer)
      this.lastTap = null
      return this.toggleZoom(point)
    }

    this.lastTap = point
    clearTimeout(this.tapTimer)
    this.tapTimer = setTimeout(() => {
      this.lastTap = null
      if (this.zoom.scale > 1) return
      const { left, width } = this.stageTarget.getBoundingClientRect()
      const across = (point.x - left) / width
      if (across < 0.25) this.previous()
      else if (across > 0.75) this.next()
      else this.chromeTarget.classList.toggle("opacity-0")
    }, TAP_MS)
  }

  // Zoom

  startPinch() {
    const [ a, b ] = [ ...this.pointers.values() ]
    this.gesture = { mode: "pinch", distance: Math.hypot(a.x - b.x, a.y - b.y) || 1, middle: this.middle(a, b), base: { ...this.zoom } }
    this.moveTrack(0, true)
  }

  // The spot between the fingers stays under the fingers.
  pinch() {
    const [ a, b ] = [ ...this.pointers.values() ]
    const { distance, middle, base } = this.gesture
    const scale = Math.min(Math.max(base.scale * Math.hypot(a.x - b.x, a.y - b.y) / distance, 0.8), MAX_SCALE * 1.2)
    const now = this.middle(a, b)
    const spot = { x: (middle.x - base.x) / base.scale, y: (middle.y - base.y) / base.scale }
    this.zoom = { scale, x: now.x - spot.x * scale, y: now.y - spot.y * scale }
    this.applyZoom(false)
  }

  toggleZoom(point) {
    if (this.zoom.scale > 1) {
      this.zoom = { scale: 1, x: 0, y: 0 }
    } else {
      const spot = this.fromCentre(point)
      this.zoom = { scale: DOUBLE_TAP_SCALE, x: spot.x - spot.x * DOUBLE_TAP_SCALE, y: spot.y - spot.y * DOUBLE_TAP_SCALE }
    }
    this.settleZoom()
  }

  // Back inside the limits: no smaller than the screen, no bigger than MAX_SCALE, and no
  // dragging an edge of the photo past the edge of the screen.
  settleZoom() {
    const image = this.image()
    if (!image) return
    const scale = Math.min(Math.max(this.zoom.scale, 1), MAX_SCALE)
    if (scale === 1) {
      this.zoom = { scale: 1, x: 0, y: 0 }
    } else {
      const ratio = scale / this.zoom.scale
      const maxX = Math.max(0, (image.offsetWidth * scale - this.stageTarget.clientWidth) / 2)
      const maxY = Math.max(0, (image.offsetHeight * scale - this.stageTarget.clientHeight) / 2)
      this.zoom = { scale, x: this.clamp(this.zoom.x * ratio, maxX), y: this.clamp(this.zoom.y * ratio, maxY) }
    }
    this.applyZoom(true)
  }

  applyZoom(animated) {
    const image = this.image()
    if (!image) return
    if (animated) this.animate(image)
    else image.style.transition = "none"
    image.style.transform = `translate(${this.zoom.x}px, ${this.zoom.y}px) scale(${this.zoom.scale})`
    this.chromeTarget.classList.toggle("opacity-0", this.zoom.scale > 1)
  }

  // Slides

  show(index, animated = true) {
    if (!this.photos?.length) return
    const previous = this.image()
    if (previous) previous.style.transform = ""

    this.index = Math.min(Math.max(index, 0), this.photos.length - 1)
    this.zoom = { scale: 1, x: 0, y: 0 }
    this.chromeTarget.style.opacity = ""
    for (const near of [ this.index - 1, this.index, this.index + 1 ]) this.load(near)
    this.moveTrack(0, animated)

    const photo = this.photos[this.index]
    this.counterTarget.textContent = this.photos.length > 1 ? `${this.index + 1} of ${this.photos.length}` : ""
    this.captionTarget.textContent = photo.photoCaption || ""
    this.textTarget.textContent = photo.photoText || ""
    this.linkTarget.textContent = photo.photoLink ? (photo.photoLinkText || "See it in its issue") : ""
    if (photo.photoLink) this.linkTarget.href = photo.photoLink
    else this.linkTarget.removeAttribute("href")
    this.previousTarget.disabled = this.index === 0
    this.nextTarget.disabled = this.index === this.photos.length - 1
    this.previousTarget.classList.toggle("opacity-30", this.index === 0)
    this.nextTarget.classList.toggle("opacity-30", this.index === this.photos.length - 1)
  }

  slide(photo) {
    const slide = document.createElement("div")
    slide.className = "grid h-full w-full shrink-0 place-items-center overflow-hidden"
    const image = document.createElement("img")
    image.alt = photo.photoCaption ? `Photo from ${photo.photoCaption}` : "Photo"
    image.draggable = false
    image.className = "max-h-full max-w-full object-contain [-webkit-user-drag:none]"
    // Its own shape before it loads, so it opens without a jump.
    if (photo.photoWidth && photo.photoHeight) {
      image.width = Number(photo.photoWidth)
      image.height = Number(photo.photoHeight)
      image.style.height = "auto"
    }
    slide.append(image)
    return slide
  }

  load(index) {
    const image = this.trackTarget.children[index]?.querySelector("img")
    const photo = this.photos[index]
    if (image && photo && !image.src) image.src = photo.photoSrc
  }

  image() {
    return this.trackTarget.children[this.index]?.querySelector("img")
  }

  moveTrack(offset, animated) {
    if (animated) this.animate(this.trackTarget)
    else this.trackTarget.style.transition = "none"
    this.trackTarget.style.transform = `translateX(calc(${-this.index * 100}% + ${offset}px))`
  }

  animate(element) {
    element.style.transition = this.reduceMotion ? "none" : "transform 220ms ease-out"
  }

  // Helpers

  middle(a, b) {
    return this.fromCentre({ x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 })
  }

  // A screen point as an offset from the middle of the viewer, where photos are centred.
  fromCentre(point) {
    const { left, top, width, height } = this.stageTarget.getBoundingClientRect()
    return { x: point.x - left - width / 2, y: point.y - top - height / 2 }
  }

  clamp(value, limit) {
    return Math.min(Math.max(value, -limit), limit)
  }
}
