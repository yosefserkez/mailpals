import { Controller } from "@hotwired/stimulus"

// Keeps the answer form as a draft on the server (AnswerDraft) while the member types,
// on the web and in the app, so it's there next time on any device. Each answer with a
// draft is marked, with its saved version beside it. Save turns drafts into answers;
// Discard throws them away. Photos join the draft as they upload (photo-upload).
const SAVE_DELAY_MS = 800

export default class extends Controller {
  static values = { url: String, legacyKey: String }
  static targets = ["notice", "status"]

  connect() {
    this.restoreLegacyDraft()
    this.flush = this.flush.bind(this)
    document.addEventListener("visibilitychange", this.flush)
    window.addEventListener("pagehide", this.flush)
  }

  disconnect() {
    this.flush()
    document.removeEventListener("visibilitychange", this.flush)
    window.removeEventListener("pagehide", this.flush)
  }

  save(event) {
    if (event?.target?.type === "file") return
    clearTimeout(this.timer)
    this.dirty = true
    this.timer = setTimeout(() => this.store(), SAVE_DELAY_MS)
  }

  // Leaving or hiding the page: send what's waiting now. keepalive lets it finish.
  flush(event) {
    if (event?.type === "visibilitychange" && document.visibilityState === "visible") return
    if (this.dirty && !this.submitted) this.store({ keepalive: true })
  }

  submitting() {
    clearTimeout(this.timer)
    this.submitted = true
    this.dirty = false
  }

  async store({ keepalive = false } = {}) {
    clearTimeout(this.timer)
    if (this.submitted) return
    this.dirty = false
    try {
      const drafts = await this.request("PATCH", this.urlValue, this.formBody(), keepalive)
      this.mark(drafts)
      this.status("Your draft is kept. Only saved answers go in the newsletter.")
    } catch (_) {
      this.dirty = true
      this.status("Your draft isn't kept right now. Check your connection, or save your answers.")
    }
  }

  async discardOne({ params: { question } }) {
    await this.discard(`${this.urlValue}?question_id=${encodeURIComponent(question)}`)
  }

  async discardAll() {
    await this.discard(this.urlValue)
  }

  // The page shows saved answers again once the draft is gone.
  async discard(url) {
    clearTimeout(this.timer)
    this.dirty = false
    try {
      await this.request("DELETE", url)
      if (window.Turbo) window.Turbo.visit(window.location.href, { action: "replace" })
      else window.location.reload()
    } catch (_) {
      this.status("Something went wrong. Try again.")
    }
  }

  refresh({ detail }) {
    if (detail?.drafts) this.mark(detail.drafts)
  }

  // A tap anywhere else closes an open draft panel.
  closeMarks({ target }) {
    this.element.querySelectorAll("details[data-draft-mark][open]").forEach((mark) => {
      if (!mark.contains(target)) mark.open = false
    })
  }

  mark(drafts) {
    const ids = new Set(drafts.map(String))
    this.element.querySelectorAll("[data-draft-question]").forEach((question) => {
      const drafted = ids.has(question.dataset.draftQuestion)
      question.querySelectorAll("[data-draft-mark]").forEach((mark) => {
        mark.hidden = !drafted
        if (!drafted) mark.open = false
      })
    })
    if (this.hasNoticeTarget) this.noticeTarget.hidden = ids.size === 0
  }

  // Words, choices and saved photos marked for removal. Photo files never go here.
  formBody() {
    const body = new FormData(this.element)
    for (const [name, value] of [...body.entries()]) {
      if (value instanceof File) body.delete(name)
    }
    return body
  }

  async request(method, url, body, keepalive = false) {
    const response = await fetch(url, {
      method,
      body,
      keepalive,
      headers: { Accept: "application/json", "X-CSRF-Token": document.querySelector("meta[name='csrf-token']")?.content || "" },
      credentials: "same-origin"
    })
    if (!response.ok) throw new Error(`draft ${response.status}`)
    return (await response.json()).drafts || []
  }

  status(text) {
    if (this.hasStatusTarget) this.statusTarget.textContent = text
  }

  // Drafts used to live only in this browser. Move one into the form, and on to the server.
  restoreLegacyDraft() {
    let draft
    try {
      draft = JSON.parse(localStorage.getItem(this.legacyKeyValue))
      localStorage.removeItem(this.legacyKeyValue)
    } catch (_) {
      return
    }
    if (!draft?.fields) return

    for (const el of this.element.elements) {
      if (!el.name || !(el.name in draft.fields) || el.closest("[data-controller~='photo-upload']")) continue
      const value = draft.fields[el.name]
      if (el.type === "radio") el.checked = value === el.value
      else if (el.type === "checkbox") el.checked = value === true
      else if (!["file", "hidden", "submit", "button"].includes(el.type)) el.value = value ?? ""
      // Never leave restored words out of sight under "More, if you're in the mood".
      if (el.type === "radio" || el.type === "checkbox" ? el.checked : value) this.unfold(el)
    }
    this.save()
  }

  unfold(field) {
    const fold = field.closest("details[data-answer-fold]")
    if (fold) fold.open = true
  }
}
