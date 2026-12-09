import { Controller } from "@hotwired/stimulus"

// Shows how many open issues wait for the member's answer on the home screen icon.
// Every page load sets it, so it clears soon after the member answers.
export default class extends Controller {
  static values = { count: Number }

  connect() {
    if (!("setAppBadge" in navigator)) return

    const result = this.countValue > 0 ? navigator.setAppBadge(this.countValue) : navigator.clearAppBadge()
    result?.catch?.(() => {})
  }
}
