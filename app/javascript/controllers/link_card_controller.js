import { Controller } from "@hotwired/stimulus"

// A video card in an answer (shared/_link_card). A tap swaps the card for the video's
// player, so the page loads no player until someone wants one. A tap with a modifier
// key, or a middle click, still opens the video on its own site.
export default class extends Controller {
  static values = { src: String, title: String }

  play(event) {
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey || event.button > 0) return
    event.preventDefault()

    const frame = document.createElement("iframe")
    frame.src = this.srcValue
    frame.title = this.titleValue
    frame.allow = "autoplay; encrypted-media; fullscreen; picture-in-picture; accelerometer; gyroscope"
    frame.allowFullscreen = true
    frame.referrerPolicy = "strict-origin-when-cross-origin"
    frame.className = "my-3 block aspect-video w-full max-w-measure rounded border-0"
    this.element.replaceWith(frame)
  }
}
