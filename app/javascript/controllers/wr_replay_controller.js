import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { events: Array }
  static targets = ["feed", "castRail", "castCard", "timeline", "eventMarkers", "turnLabel", "eventCount"]

  connect() {
    this.currentTurn = 0
    this.maxTurn = this.getMaxTurn()
    this.playing = false

    if (this.hasEventCountTarget) {
      this.eventCountTarget.textContent = `${this.eventsValue.length} events`
    }
  }

  getMaxTurn() {
    if (!this.eventsValue || this.eventsValue.length === 0) return 0
    return Math.max(...this.eventsValue.map(e => e.turn || 0))
  }

  scrub(e) {
    const rect = this.timelineTarget.getBoundingClientRect()
    const x = e.clientX - rect.left
    const pct = x / rect.width
    this.currentTurn = Math.round(pct * this.maxTurn)
    this.render()
  }

  play() {
    this.playing = true
    this.currentTurn = 0
    this.playStep()
  }

  playStep() {
    if (!this.playing || this.currentTurn >= this.maxTurn) {
      this.playing = false
      return
    }
    this.currentTurn++
    this.render()
    setTimeout(() => this.playStep(), 500)
  }

  render() {
    if (this.hasTurnLabelTarget) {
      this.turnLabelTarget.textContent = `Turn ${this.currentTurn} / ${this.maxTurn}`
    }

    if (this.hasFeedTarget) {
      this.feedTarget.innerHTML = ""
      const events = this.eventsValue.filter(e => (e.turn || 0) <= this.currentTurn)

      events.forEach(event => {
        const el = document.createElement("div")
        el.className = "wr-event-interstitial"
        const color = this.getEventColor(event.type)
        el.style.setProperty("--wr-event-color", color)

        let effectsHtml = ""
        if (event.effects) {
          effectsHtml = '<div class="wr-event-interstitial__effects">'
          for (const [metric, delta] of Object.entries(event.effects)) {
            const sign = delta >= 0 ? "+" : ""
            const cls = delta >= 0 ? "wr-effect--up" : "wr-effect--down"
            effectsHtml += `<span class="wr-effect ${cls}">${metric} ${sign}${delta}</span>`
          }
          effectsHtml += "</div>"
        }

        el.innerHTML = `
          <div class="wr-event-interstitial__header">
            <span class="wr-event-interstitial__name">${(event.type || 'event').toUpperCase()}</span>
            <span class="wr-event-interstitial__character">— ${event.character || ''}</span>
          </div>
          ${effectsHtml}
        `
        this.feedTarget.appendChild(el)
      })
    }
  }

  getEventColor(type) {
    const colors = {
      betrayal: "#d9534f",
      epiphany: "#e8a838",
      breakdown: "#9b6fe8",
      reconciliation: "#5cb85c",
      defiance: "#e87838"
    }
    return colors[type] || "#7c6fe8"
  }
}
