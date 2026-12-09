import { Controller } from "@hotwired/stimulus"

// Keeps an unsent answer in this browser (web and installed app) until it is saved.
// Every keystroke updates the draft. A successful save clears it. Photos are not kept:
// browsers can't store a picked file.
const SAVE_DELAY_MS = 400
const KEEP_FOR_MS = 60 * 24 * 60 * 60 * 1000

export default class extends Controller {
  static values = { key: String }
  static targets = ["notice", "savedAt"]

  connect() {
    this.initial = this.read()
    const draft = this.load()
    if (draft && !this.same(draft.fields, this.initial)) {
      this.write(draft.fields)
      this.showNotice(draft.savedAt)
    }
  }

  disconnect() {
    clearTimeout(this.timer)
  }

  save() {
    clearTimeout(this.timer)
    this.timer = setTimeout(() => this.store(), SAVE_DELAY_MS)
  }

  submitted(event) {
    if (event.detail?.success) this.clear()
  }

  discard() {
    this.write(this.initial)
    this.clear()
  }

  store() {
    const fields = this.read()
    if (this.same(fields, this.initial)) return this.clear()

    try {
      localStorage.setItem(this.keyValue, JSON.stringify({ fields, savedAt: Date.now() }))
    } catch (_) {
      // Storage full or blocked (private mode). The form still works.
    }
  }

  load() {
    try {
      const draft = JSON.parse(localStorage.getItem(this.keyValue))
      if (!draft?.fields) return null
      if (Date.now() - draft.savedAt > KEEP_FOR_MS) return this.clear()
      return draft
    } catch (_) {
      return null
    }
  }

  clear() {
    clearTimeout(this.timer)
    try { localStorage.removeItem(this.keyValue) } catch (_) {}
    if (this.hasNoticeTarget) this.noticeTarget.hidden = true
    return null
  }

  showNotice(savedAt) {
    if (!this.hasNoticeTarget) return
    if (this.hasSavedAtTarget && savedAt) {
      this.savedAtTarget.textContent = new Date(savedAt).toLocaleString([], { dateStyle: "medium", timeStyle: "short" })
    }
    this.noticeTarget.hidden = false
  }

  // Text, radio and checkbox values by field name. Files, hidden fields, buttons and the
  // photo picker (its delete boxes share one name) are skipped.
  read() {
    const fields = {}
    for (const el of this.fields) {
      if (el.type === "radio") {
        if (el.checked) fields[el.name] = el.value
        else if (!(el.name in fields)) fields[el.name] = null
      } else if (el.type === "checkbox") {
        fields[el.name] = el.checked
      } else {
        fields[el.name] = el.value
      }
    }
    return fields
  }

  write(fields) {
    for (const el of this.fields) {
      if (!(el.name in fields)) continue
      const value = fields[el.name]
      if (el.type === "radio") el.checked = value === el.value
      else if (el.type === "checkbox") el.checked = value === true
      else el.value = value ?? ""
    }
  }

  same(a, b) {
    const keys = new Set([...Object.keys(a || {}), ...Object.keys(b || {})])
    return [...keys].every((key) => (a?.[key] ?? null) === (b?.[key] ?? null))
  }

  get fields() {
    return [...this.element.elements].filter((el) =>
      el.name && !el.disabled && !["file", "hidden", "submit", "button", "reset"].includes(el.type) &&
      el.name !== "authenticity_token" &&
      !el.closest("[data-controller~='photo-upload']")
    )
  }
}
