import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { sessionId: String }

  async switch(event) {
    const mode = event.currentTarget.dataset.mode
    if (!mode || !this.sessionIdValue) return

    // Update active state
    this.element.querySelectorAll(".mode-btn").forEach(btn => {
      btn.classList.toggle("active", btn.dataset.mode === mode)
    })

    try {
      const resp = await fetch(`/trip/sessions/${this.sessionIdValue}`, {
        method: "PATCH",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')?.content || ""
        },
        body: JSON.stringify({ stream_mode: mode })
      })

      if (resp.ok) {
        // Reload the page to re-render with new mode
        window.location.reload()
      }
    } catch (e) {
      console.error("Mode switch failed:", e)
    }
  }
}
