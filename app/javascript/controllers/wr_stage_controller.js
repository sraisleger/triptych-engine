import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { sceneId: Number, projectId: Number }
  static targets = ["feed", "castRail", "typingIndicator", "typingName", "turnCount", "elapsed", "castCard", "castTurns"]

  connect() {
    this.startTime = Date.now()
    this.turnNumber = 0
    this.subscribeToChannel()
    this.startTimer()
  }

  disconnect() {
    if (this.subscription) {
      this.subscription.unsubscribe()
    }
    if (this.timerInterval) {
      clearInterval(this.timerInterval)
    }
  }

  subscribeToChannel() {
    if (typeof ActionCable === "undefined") return

    this.subscription = ActionCable.subscriptions.create(
      { channel: "WritersRoom::SceneExecutionChannel", scene_id: this.sceneIdValue },
      {
        received: (data) => this.handleBroadcast(data)
      }
    )
  }

  handleBroadcast(data) {
    switch (data.type) {
      case "typing":
        this.showTyping(data.character_name)
        break
      case "dialog_chunk":
        this.hideTyping()
        this.appendDialogChunk(data)
        break
      case "dialog_complete":
        this.hideTyping()
        this.finalizeDialog(data)
        this.incrementTurn(data)
        break
      case "stage_direction":
        this.hideTyping()
        this.appendStageDirection(data)
        break
      case "narrative_event":
        this.appendNarrativeEvent(data)
        break
      case "status":
        this.handleStatusChange(data)
        break
      case "phase":
        this.updatePhase(data)
        break
      case "vitals":
        this.updateVitals(data)
        break
    }
  }

  showTyping(name) {
    if (this.hasTypingIndicatorTarget) {
      this.typingIndicatorTarget.style.display = "flex"
      if (this.hasTypingNameTarget && name) {
        this.typingNameTarget.textContent = `${name} is thinking…`
      }
    }
  }

  hideTyping() {
    if (this.hasTypingIndicatorTarget) {
      this.typingIndicatorTarget.style.display = "none"
    }
  }

  appendDialogChunk(data) {
    let bubble = this.feedTarget.querySelector(`[data-dialog-id="${data.dialog_id}"]`)
    if (!bubble) {
      bubble = document.createElement("div")
      bubble.className = "wr-transcript__line"
      bubble.dataset.dialogId = data.dialog_id
      bubble.innerHTML = `
        <span class="wr-transcript__turn">#${data.turn || '?'}</span>
        <div class="wr-transcript__speaker" style="color:${data.character_color || 'var(--wr-text-primary)'}">${data.character_name || 'Unknown'}</div>
        <div class="wr-transcript__dialog"></div>
      `
      this.feedTarget.appendChild(bubble)
    }
    const dialogEl = bubble.querySelector(".wr-transcript__dialog")
    dialogEl.textContent += data.chunk || ""
    this.feedTarget.scrollTop = this.feedTarget.scrollHeight
  }

  finalizeDialog(data) {
    const bubble = this.feedTarget.querySelector(`[data-dialog-id="${data.dialog_id}"]`)
    if (bubble) {
      const dialogEl = bubble.querySelector(".wr-transcript__dialog")
      if (data.full_text) {
        dialogEl.textContent = data.full_text
      }
    }
  }

  appendStageDirection(data) {
    const dir = document.createElement("p")
    dir.className = "wr-transcript__direction"
    dir.textContent = data.text || data.content
    this.feedTarget.appendChild(dir)
    this.feedTarget.scrollTop = this.feedTarget.scrollHeight
  }

  appendNarrativeEvent(data) {
    const eventEl = document.createElement("div")
    eventEl.className = "wr-event-interstitial"
    const color = this.getEventColor(data.event_type)
    eventEl.style.setProperty("--wr-event-color", color)

    let effectsHtml = ""
    if (data.effects) {
      effectsHtml = '<div class="wr-event-interstitial__effects">'
      for (const [metric, delta] of Object.entries(data.effects)) {
        const sign = delta >= 0 ? "+" : ""
        const cls = delta >= 0 ? "wr-effect--up" : "wr-effect--down"
        effectsHtml += `<span class="wr-effect ${cls}">${metric} ${sign}${delta}</span>`
      }
      effectsHtml += "</div>"
    }

    eventEl.innerHTML = `
      <div class="wr-event-interstitial__header">
        <span>${this.getEventIcon(data.event_type)}</span>
        <span class="wr-event-interstitial__name">${(data.event_type || 'event').toUpperCase()}</span>
        <span class="wr-event-interstitial__character">— ${data.character_name || ''}</span>
      </div>
      ${effectsHtml}
    `
    this.feedTarget.appendChild(eventEl)
    this.feedTarget.scrollTop = this.feedTarget.scrollHeight
  }

  handleStatusChange(data) {
    if (data.status === "completed" || data.status === "failed") {
      this.hideTyping()
    }
  }

  updatePhase(data) {
    const clock = this.element.querySelector(".wr-phase-clock")
    if (!clock) return
    const segments = clock.querySelectorAll(".wr-phase-clock__segment")
    const phases = ["opening", "rising", "middle", "climax", "resolution"]
    const currentIdx = phases.indexOf(data.phase)

    segments.forEach((seg, i) => {
      seg.classList.remove("wr-phase-clock__segment--done", "wr-phase-clock__segment--current")
      if (i < currentIdx) seg.classList.add("wr-phase-clock__segment--done")
      if (i === currentIdx) seg.classList.add("wr-phase-clock__segment--current")
    })

    const label = clock.querySelector(".wr-phase-clock__label")
    if (label) label.textContent = data.phase
  }

  updateVitals(data) {
    if (!data.character_id || !data.metrics) return
    const castCard = this.castCardTargets.find(c => c.dataset.characterId == data.character_id)
    if (!castCard) return

    const vitalsStrip = castCard.querySelector(".wr-vitals-strip")
    if (!vitalsStrip) return

    const bars = vitalsStrip.querySelectorAll(".wr-vital__bar")
    const metrics = ["cynicism", "hope", "anxiety", "confidence", "trust", "exhaustion", "emotional_openness"]
    metrics.forEach((metric, i) => {
      if (bars[i] && data.metrics[metric] != null) {
        bars[i].style.height = (data.metrics[metric] / 10 * 100) + "%"
        bars[i].style.opacity = "1"
        setTimeout(() => { bars[i].style.opacity = "0.85" }, 600)
      }
    })
  }

  incrementTurn(data) {
    this.turnNumber++
    if (this.hasTurnCountTarget) {
      this.turnCountTarget.textContent = `Turn ${this.turnNumber}`
    }
    if (data.character_id && this.hasCastTurnsTarget) {
      const turnsEl = this.castTurnsTargets.find(t => t.dataset.characterId == data.character_id)
      if (turnsEl) {
        const current = parseInt(turnsEl.textContent) || 0
        turnsEl.textContent = `${current + 1} turns`
      }
    }
  }

  startTimer() {
    this.timerInterval = setInterval(() => {
      if (!this.hasElapsedTarget) return
      const elapsed = Math.floor((Date.now() - this.startTime) / 1000)
      const mins = Math.floor(elapsed / 60).toString().padStart(2, "0")
      const secs = (elapsed % 60).toString().padStart(2, "0")
      this.elapsedTarget.textContent = `${mins}:${secs}`
    }, 1000)
  }

  pause() {
    if (this.subscription) {
      this.subscription.perform("pause")
    }
  }

  resume() {
    if (this.subscription) {
      this.subscription.perform("resume")
    }
  }

  stop() {
    if (this.subscription) {
      this.subscription.perform("stop")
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

  getEventIcon(type) {
    const icons = {
      betrayal: "💔",
      epiphany: "💡",
      breakdown: "⚡",
      reconciliation: "🤝",
      defiance: "🔥"
    }
    return icons[type] || "✨"
  }
}
