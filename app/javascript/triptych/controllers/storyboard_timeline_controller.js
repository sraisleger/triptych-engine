import { Controller } from "@hotwired/stimulus"

// Scene-editor timeline: waveform playback, click-to-scrub, playhead,
// keyboard map. Server forms remain the source of truth — this controller
// only fills split timestamps and drives the preview audio.
export default class extends Controller {
  static targets = ["lane", "scrubber", "playhead", "clock", "splitms"]
  static values = { audioUrl: String, pending: Boolean }

  connect() {
    this.audio = null
    this.boundTick = this.tick.bind(this)
    if (this.audioUrlValue) {
      this.audio = new Audio(this.audioUrlValue)
      this.audio.preload = "auto"
      this.audio.addEventListener("timeupdate", this.boundTick)
    }
    this.boundKeys = this.onKeydown.bind(this)
    document.addEventListener("keydown", this.boundKeys)

    // Short polling fallback (no ActionCable in VAMP): while generated
    // plates are pending, reload the scene every few seconds so their
    // status/final images appear without manual refresh.
    if (this.pendingValue) {
      this.reloadTimer = setTimeout(() => window.location.reload(), 5000)
    }
  }

  disconnect() {
    if (this.reloadTimer) clearTimeout(this.reloadTimer)
    document.removeEventListener("keydown", this.boundKeys)
    if (this.audio) {
      this.audio.removeEventListener("timeupdate", this.boundTick)
      this.audio.pause()
    }
  }

  toggle() {
    if (!this.audio) return
    this.audio.paused ? this.audio.play() : this.audio.pause()
  }

  scrub(event) {
    if (!this.audio) return
    const rect = this.scrubberTarget.getBoundingClientRect()
    const ratio = Math.min(1, Math.max(0, (event.clientX - rect.left) / rect.width))
    this.audio.currentTime = ratio * (this.durationMs() / 1000)
    this.tick()
  }

  onKeydown(event) {
    if (event.target.matches("input, textarea, select")) return
    if (!this.audio) return
    if (event.key === " ") { event.preventDefault(); this.toggle() }
    if (event.key === "ArrowLeft") { this.audio.currentTime = Math.max(0, this.audio.currentTime - 5); this.tick() }
    if (event.key === "ArrowRight") { this.audio.currentTime = this.audio.currentTime + 5; this.tick() }
  }

  tick() {
    if (!this.audio) return
    const ms = this.audio.currentTime * 1000
    const duration = this.durationMs()
    if (this.hasPlayheadTarget && duration > 0) {
      this.playheadTarget.style.left = `${(ms / duration) * 100}%`
    }
    if (this.hasClockTarget) {
      this.clockTarget.textContent = this.fmt(this.audio.currentTime)
    }
    // Every frame's split form tracks the live playhead; submitting is only
    // valid when the playhead is inside that frame's range (server-validated).
    this.splitmsTargets.forEach((input) => { input.value = Math.round(ms) })
  }

// PATCH-on-blur: notes fields autosubmit their form when edited and left.
// The explicit Save button remains for non-JS and batch edits.
autosubmit(event) {
  const field = event.target
  if (!field.matches("textarea, select")) return
  if (field.value === field.dataset.originalValue) return
  field.closest("form")?.requestSubmit()
}

snapshot(event) {
  const field = event.target
  if (field.matches("textarea, select")) field.dataset.originalValue = field.value
}

  durationMs() {
    return parseInt(this.laneTarget.dataset.durationMs || "0", 10)
  }

  fmt(seconds) {
    const m = Math.floor(seconds / 60)
    const s = Math.floor(seconds % 60).toString().padStart(2, "0")
    return `${m}:${s}`
  }
}
