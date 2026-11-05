import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { sessionId: String }

  connect() {
    this.lastSectionPosition = null
    this.beaconInterval = null
    this.audio = null

    // Listen for transport controller's audio ready event
    this.element.addEventListener("triptych:audio:ready", ((event) => {
      this.audio = event.detail.audio
      this.audio.addEventListener("timeupdate", this.onTimeUpdate.bind(this))
      this.audio.addEventListener("play", this.startBeaconing.bind(this))
      this.audio.addEventListener("pause", this.stopBeaconing.bind(this))
    }).bind(this))

    // Also check if audio already exists (transport set up before beacon connected)
    if (this.element._triptychAudio) {
      this.audio = this.element._triptychAudio
      this.audio.addEventListener("timeupdate", this.onTimeUpdate.bind(this))
      this.audio.addEventListener("play", this.startBeaconing.bind(this))
      this.audio.addEventListener("pause", this.stopBeaconing.bind(this))
    }
  }

  disconnect() {
    this.stopBeaconing()
  }

  onTimeUpdate() {
    if (!this.audio) return
    const playhead = this.audio.currentTime

    // Determine current section from playhead
    const sectionPosition = this.computeSectionPosition(playhead)

    if (sectionPosition !== this.lastSectionPosition) {
      this.lastSectionPosition = sectionPosition
      this.sendBeacon(playhead, sectionPosition, true)
    }
  }

  startBeaconing() {
    if (this.beaconInterval) clearInterval(this.beaconInterval)
    this.beaconInterval = setInterval(() => {
      if (this.audio && !this.audio.paused) {
        const playhead = this.audio.currentTime
        const sectionPosition = this.computeSectionPosition(playhead)
        this.sendBeacon(playhead, sectionPosition, false)
      }
    }, 10000)
  }

  stopBeaconing() {
    if (this.beaconInterval) {
      clearInterval(this.beaconInterval)
      this.beaconInterval = null
    }
  }

  computeSectionPosition(playhead) {
    const sections = this.element.querySelectorAll("[data-start-time]")
    if (!sections || sections.length === 0) return 0

    let pos = 0
    sections.forEach((el, i) => {
      const start = parseFloat(el.dataset.startTime)
      if (playhead >= start) pos = i
    })
    return pos
  }

  async sendBeacon(playhead, sectionPosition, sectionChanged) {
    if (!this.sessionIdValue) return

    const data = {
      playhead: playhead,
      section_position: sectionPosition,
      playing: !this.audio?.paused,
      seek: sectionChanged
    }

    try {
      const resp = await fetch(`/trip/sessions/${this.sessionIdValue}/beacon`, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')?.content || "",
          "Accept": "text/vnd.turbo-stream.html, application/json"
        },
        body: JSON.stringify(data),
        keepalive: true
      })

      if (resp.ok && sectionChanged) {
        const phase = resp.headers.get("X-Triptych-Phase")
        if (phase) this.updatePhase(phase)

        const pos = resp.headers.get("X-Triptych-Section-Position")
        if (pos !== null) this.highlightTimelineSection(parseInt(pos, 10))

        const contentType = resp.headers.get("Content-Type") || ""
        if (contentType.includes("text/vnd.turbo-stream.html")) {
          const html = await resp.text()
          this.processTurboStream(html)
        }
      }
    } catch (e) {
      // Silent fail — beacon is best-effort
    }
  }

  updatePhase(phase) {
    const stage = this.element
    const currentClass = stage.className
    const newClass = currentClass.replace(/\bphase-\S+/g, "").trim() + ` phase-${phase}`
    stage.className = newClass
    stage.dispatchEvent(new CustomEvent("triptych:phase:change", { detail: { phase } }))
  }

  highlightTimelineSection(position) {
    const sections = this.element.querySelectorAll("[data-start-time]")
    sections.forEach((el, i) => {
      el.classList.toggle("active", i === position)
    })
  }

  processTurboStream(html) {
    const tmp = document.createElement("template")
    tmp.innerHTML = html
    tmp.content.querySelectorAll("turbo-stream").forEach((stream) => {
      const action = stream.getAttribute("action")
      const target = stream.getAttribute("target")
      if (!target) return
      const targetEl = document.getElementById(target)
      if (!targetEl) return
      const content = stream.querySelector("template")?.content
      if (action === "replace" && content) {
        targetEl.replaceWith(content.cloneNode(true))
        if (target === "triptych-cut-ribbon") {
          const newRibbon = document.getElementById("triptych-cut-ribbon")
          if (newRibbon) newRibbon.dispatchEvent(new CustomEvent("triptych:ribbon:updated"))
        }
      }
    })
  }
}
