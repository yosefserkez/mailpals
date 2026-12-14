import { Controller } from "@hotwired/stimulus"
import Compressor from "compressorjs"

// Photos for one answer. A picked photo is shrunk in the browser, then stored on the
// member's draft right away (AnswerPhotosController), so Save never waits on an upload.
// Save waits for uploads still running, and stops for one that failed. Saved photos get
// a remove switch: a checkbox the form sends, kept in the draft by answer-draft.
const LONG_EDGE = 2048
const QUALITY = 0.82
const AT_ONCE = 2
const KEEP_AS_IS = ["image/gif"] // shrinking would stop the animation
const HEIC = /\.(heic|heif)$/i

export default class extends Controller {
  static targets = ["picker", "list", "template", "saved", "draft", "add", "hint", "error"]
  static values = { question: Number, uploadUrl: String, removeUrl: String, max: Number, maxBytes: Number }

  connect() {
    this.pickerTarget.removeAttribute("name") // photos go to the draft, not with the form
    this.queue = []
    this.running = 0
    this.form = this.element.closest("form")
    this.holdSubmit = this.holdSubmit.bind(this)
    this.form?.addEventListener("submit", this.holdSubmit)
    this.refresh()
  }

  disconnect() {
    this.form?.removeEventListener("submit", this.holdSubmit)
    this.draftTargets.forEach((item) => this.forget(item))
  }

  pick() {
    const files = [...this.pickerTarget.files]
    this.pickerTarget.value = ""
    this.showError("")

    const room = this.maxValue - this.count
    if (files.length > room) {
      this.showError(room > 0
        ? `You can add ${room} more ${room === 1 ? "photo" : "photos"}. Each issue takes up to ${this.maxValue}.`
        : `You have ${this.maxValue} photos, the most for one issue. Remove one to add another.`)
    }
    files.slice(0, Math.max(room, 0)).forEach((file) => this.add(file))
    this.refresh()
  }

  add(file) {
    if (!file.type.startsWith("image/") && !HEIC.test(file.name)) {
      this.showError(`${file.name} isn't a photo.`)
      return
    }
    const item = this.templateTarget.content.firstElementChild.cloneNode(true)
    item.photo = { file, state: "waiting" }
    this.preview(item, file)
    this.listTarget.append(item)
    item.scrollIntoView({ inline: "end", block: "nearest", behavior: "smooth" })
    this.enqueue(item)
  }

  enqueue(item) {
    item.photo.state = "waiting"
    this.setTag(item, "Uploading")
    this.showRetry(item, false)
    this.queue.push(item)
    this.pump()
  }

  pump() {
    while (this.running < AT_ONCE && this.queue.length) {
      const item = this.queue.shift()
      if (!item.isConnected) continue
      this.running++
      this.upload(item).finally(() => {
        this.running--
        this.pump()
        this.resumeSubmit()
      })
    }
  }

  async upload(item) {
    item.photo.state = "uploading"
    const file = await this.shrink(item.photo.file)
    if (!item.isConnected) return
    if (file.size > this.maxBytesValue) return this.failed(item, `${file.name} is too big. Pick one under ${Math.round(this.maxBytesValue / 1048576)} MB.`, false)

    const body = new FormData()
    body.append("question_id", this.questionValue)
    body.append("photo", file, file.name)
    try {
      const response = await this.send("POST", this.uploadUrlValue, body, (share) => {
        this.part(item, "progress").style.width = `${Math.round(share * 100)}%`
      })
      if (!item.isConnected) return this.removeOnServer(response.id) // removed while it uploaded
      item.photo.state = "done"
      item.dataset.photoId = response.id
      this.enableCaption(item, response.blob_id)
      this.part(item, "bar").hidden = true
      this.setTag(item, "Draft")
      this.changed(response.drafts)
    } catch (error) {
      this.failed(item, error.message || "That photo didn't upload. Check your connection and try again.", error.retry !== false)
    }
  }

  // The caption box and the photo's place in the order go live once the photo is
  // stored: both carry its blob id.
  enableCaption(item, blobId) {
    if (!blobId) return
    const caption = this.part(item, "caption")
    if (caption) {
      caption.name = caption.dataset.name.replace("__BLOB__", blobId)
      caption.disabled = false
    }
    const order = this.part(item, "order")
    if (order) {
      order.name = order.dataset.name
      order.value = blobId
      order.disabled = false
    }
  }

  failed(item, message, canRetry = true) {
    item.photo.state = "failed"
    item.photo.error = message
    item.photo.canRetry = canRetry
    this.part(item, "bar").hidden = true
    this.setTag(item, "Not uploaded")
    this.showRetry(item, canRetry)
    this.showError(message)
  }

  showRetry(item, show) {
    const retry = this.part(item, "retry")
    retry.classList.toggle("hidden", !show)
    retry.classList.toggle("grid", show)
  }

  retry({ currentTarget }) {
    const item = currentTarget.closest("li")
    this.part(item, "bar").hidden = false
    this.showError("")
    this.enqueue(item)
  }

  async removeDraft({ currentTarget }) {
    const item = currentTarget.closest("li")
    const id = item.dataset.photoId
    this.forget(item)
    item.remove()
    this.refresh()
    this.resumeSubmit()
    if (id) await this.removeOnServer(id)
  }

  async removeOnServer(id) {
    try {
      const response = await this.send("DELETE", this.removeUrlValue.replace("__ID__", id))
      this.changed(response.drafts)
    } catch (error) {
      this.showError(error.message || "That photo is still in your draft. Try removing it again.")
    }
  }

  // Shrinks big photos and turns them into JPEGs, which keeps uploads quick. A photo the
  // browser can't read (HEIC outside Safari) goes as it is: the server takes it.
  shrink(file) {
    if (KEEP_AS_IS.includes(file.type)) return Promise.resolve(file)
    return new Promise((resolve) => {
      new Compressor(file, {
        maxWidth: LONG_EDGE,
        maxHeight: LONG_EDGE,
        quality: QUALITY,
        mimeType: "image/jpeg",
        success: (result) => resolve(result === file ? file : new File([result], this.jpegName(file.name), { type: result.type })),
        error: () => resolve(HEIC.test(file.name) && !file.type ? new File([file], file.name, { type: "image/heic" }) : file)
      })
    })
  }

  jpegName(name) {
    return name.replace(/\.[^.]+$/, "") + ".jpg"
  }

  preview(item, file) {
    const img = this.part(item, "thumb")
    item.photo.url = URL.createObjectURL(file)
    img.onerror = () => { img.alt = file.name }
    img.src = item.photo.url
    // A tap opens it in the photo viewer, even before it finishes uploading.
    const view = this.part(item, "view")
    if (view) view.dataset.photoSrc = item.photo.url
  }

  forget(item) {
    if (item.photo?.url) URL.revokeObjectURL(item.photo.url)
  }

  // XHR, not fetch, for upload progress.
  send(method, url, body, onProgress) {
    return new Promise((resolve, reject) => {
      const xhr = new XMLHttpRequest()
      xhr.open(method, url)
      xhr.responseType = "json"
      xhr.setRequestHeader("Accept", "application/json")
      xhr.setRequestHeader("X-CSRF-Token", document.querySelector("meta[name='csrf-token']")?.content || "")
      if (onProgress) xhr.upload.onprogress = (event) => event.lengthComputable && onProgress(event.loaded / event.total)
      xhr.onload = () => {
        if (xhr.status >= 200 && xhr.status < 300) return resolve(xhr.response || {})
        const error = new Error(xhr.response?.error || "")
        // Only a refusal with a reason (not a photo, too many) is final. Anything else
        // can work a second time, so it gets Try again.
        error.retry = !(xhr.status === 422 && xhr.response?.error)
        reject(error)
      }
      xhr.onerror = () => reject(new Error(""))
      xhr.send(body)
    })
  }

  // Save waits for uploads still running, then goes on by itself. A failed photo stops
  // it: the member either tries again or removes it, so no photo is lost quietly.
  holdSubmit(event) {
    const failed = this.draftTargets.find((item) => item.photo?.state === "failed")
    if (failed) {
      event.preventDefault()
      event.stopImmediatePropagation()
      this.showError(failed.photo.canRetry
        ? "A photo didn't upload. Tap Try again on it, or remove it, then save."
        : `${failed.photo.error} Remove it with ✕, then save.`)
      return
    }
    if (this.busy) {
      event.preventDefault()
      event.stopImmediatePropagation()
      this.waitingSubmitter = event.submitter || null
      this.hintTarget.textContent = "Finishing your photo uploads. Saving right after."
    }
  }

  resumeSubmit() {
    if (this.busy || this.waitingSubmitter === undefined) return
    const submitter = this.waitingSubmitter
    this.waitingSubmitter = undefined
    this.refresh()
    this.form.requestSubmit(submitter) // a failed photo stops it again in holdSubmit
  }

  get busy() {
    return this.draftTargets.some((item) => ["waiting", "uploading"].includes(item.photo?.state))
  }

  // Photos the answer will have: saved ones not marked for removal, plus drafts.
  get count() {
    const kept = this.savedTargets.filter((item) => !item.querySelector("input[type=checkbox]").checked).length
    return kept + this.draftTargets.length
  }

  refresh() {
    const count = this.count
    this.addTarget.hidden = count >= this.maxValue
    const sortHint = this.element.querySelector("[data-photo-sort-hint]")
    if (sortHint) sortHint.hidden = this.listTarget.children.length < 2
    this.hintTarget.textContent = count ? `${count} of ${this.maxValue} photos.` : `Up to ${this.maxValue} photos.`
  }

  changed(drafts) {
    this.refresh()
    this.dispatch("changed", { detail: { drafts }, prefix: "answer-draft" })
  }

  setTag(item, text) {
    this.part(item, "tag").textContent = text
  }

  part(item, role) {
    return item.querySelector(`[data-role='${role}']`)
  }

  showError(message) {
    this.errorTarget.textContent = message
    this.errorTarget.hidden = !message
  }
}
