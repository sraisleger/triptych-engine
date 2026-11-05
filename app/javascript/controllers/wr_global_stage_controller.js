import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  connect() {
    this.subscribeToChannel()
  }

  disconnect() {
    if (this.subscription) {
      this.subscription.unsubscribe()
    }
  }

  subscribeToChannel() {
    if (typeof ActionCable === "undefined") return

    this.subscription = ActionCable.subscriptions.create(
      { channel: "WritersRoom::StageChannel" },
      {
        received: (data) => this.handleBroadcast(data)
      }
    )
  }

  handleBroadcast(data) {
    if (data.type === "scene_count") {
      this.updateIndicator(data.count)
    }
  }

  updateIndicator(count) {
    const indicator = document.querySelector(".wr-live-indicator")
    const badge = document.querySelector(".wr-rail__badge")

    if (count > 0) {
      if (indicator) indicator.style.display = "inline-flex"
      if (badge) {
        badge.style.display = "flex"
        badge.textContent = count
      }
    } else {
      if (indicator) indicator.style.display = "none"
      if (badge) badge.style.display = "none"
    }
  }
}
