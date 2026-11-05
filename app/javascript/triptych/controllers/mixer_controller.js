import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["fader", "gainDisplay"]
  static values = { sessionId: String, takeId: String }

  connect() {
    this.gains = {}
    this.muted = new Set()
    this.soloed = new Set()
    this.debounceTimer = null

    // Initialize gains from faders
    this.faderTargets.forEach(f => {
      this.gains[f.dataset.stemId] = parseFloat(f.value) / 100
    })
  }

  updateGain(event) {
    const stemId = event.target.dataset.stemId
    const gain = parseFloat(event.target.value) / 100
    this.gains[stemId] = gain

    // Update display
    const display = event.target.parentElement.querySelector(".ss-gain")
    if (display) display.textContent = `${Math.round(gain * 100)}%`

    this.scheduleUpdate()
  }

  toggleMute(event) {
    const stemId = event.target.dataset.stemId
    const btn = event.target

    if (this.muted.has(stemId)) {
      this.muted.delete(stemId)
      btn.classList.remove("active")
      this.gains[stemId] = this.getFaderValue(stemId)
    } else {
      this.muted.add(stemId)
      btn.classList.add("active")
      this.gains[stemId] = 0
    }

    this.scheduleUpdate()
  }

  toggleSolo(event) {
    const stemId = event.target.dataset.stemId
    const btn = event.target

    if (this.soloed.has(stemId)) {
      this.soloed.delete(stemId)
      btn.classList.remove("active")
    } else {
      this.soloed.add(stemId)
      btn.classList.add("active")
    }

    // Recompute gains based on solo state
    if (this.soloed.size > 0) {
      Object.keys(this.gains).forEach(id => {
        this.gains[id] = this.soloed.has(id) ? this.getFaderValue(id) : 0
      })
    } else {
      // Restore from faders, respecting mutes
      Object.keys(this.gains).forEach(id => {
        this.gains[id] = this.muted.has(id) ? 0 : this.getFaderValue(id)
      })
    }

    this.scheduleUpdate()
  }

  reset() {
    this.muted.clear()
    this.soloed.clear()
    this.faderTargets.forEach(f => {
      f.value = 100
      this.gains[f.dataset.stemId] = 1.0
      const display = f.parentElement.querySelector(".ss-gain")
      if (display) display.textContent = "100%"
    })
    document.querySelectorAll(".ss-mute, .ss-solo").forEach(b => b.classList.remove("active"))
    this.scheduleUpdate()
  }

  getFaderValue(stemId) {
    const fader = this.faderTargets.find(f => f.dataset.stemId === stemId)
    return fader ? parseFloat(fader.value) / 100 : 1.0
  }

  scheduleUpdate() {
    if (this.debounceTimer) clearTimeout(this.debounceTimer)
    this.debounceTimer = setTimeout(() => this.sendUpdate(), 400)
  }

  async sendUpdate() {
    if (!this.sessionIdValue) return

    try {
      await fetch(`/trip/sessions/${this.sessionIdValue}/mixer`, {
        method: "PATCH",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')?.content || ""
        },
        body: JSON.stringify({ gains: this.gains })
      })
    } catch (e) {
      // Silent fail — mixer updates are best-effort
    }
  }
}
