import { Controller } from "@hotwired/stimulus"

// Sends the browser's time zone for a user who has none yet, so reminder emails give
// times they recognize. The server stops rendering this once it knows the zone.
export default class extends Controller {
  static values = { url: String }

  connect() {
    const zone = Intl.DateTimeFormat().resolvedOptions().timeZone
    if (!zone) return

    fetch(this.urlValue, {
      method: "PATCH",
      headers: {
        "Content-Type": "application/json",
        "X-CSRF-Token": document.querySelector("meta[name='csrf-token']")?.content
      },
      body: JSON.stringify({ time_zone: zone }),
      credentials: "same-origin"
    }).catch(() => {})
  }
}
