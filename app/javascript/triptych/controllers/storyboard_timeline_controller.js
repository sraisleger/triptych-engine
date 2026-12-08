import { Controller } from "@hotwired/stimulus"

// Scene-editor timeline: waveform playback, scrubbing, lyric/beat layer
// toggles (L/B), click-to-seek lyrics rail, and frame drag/resize with
// structural snapping. Server forms remain the source of truth — drags
// submit the frame's PATCH form with ordinal-addressed snap metadata.
export default class extends Controller {
  static targets = ["lane", "scrubber", "playhead", "clock", "splitms", "linesLayer", "beatsLayer", "lyricLine"]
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
    this.snaps = []
    try { this.snaps = JSON.parse(this.laneTarget.dataset.snapTargets || "[]") } catch (e) { this.snaps = [] }
    this.linesVisible = false
    this.beatsVisible = false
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
    if (!this.audio || this.dragging) return
    const rect = this.scrubberTarget.getBoundingClientRect()
    const ratio = Math.min(1, Math.max(0, (event.clientX - rect.left) / rect.width))
    this.audio.currentTime = ratio * (this.durationMs() / 1000)
    this.tick()
  }

  // Click-to-seek from the lyrics rail: data-ms on the clicked element.
  seek(event) {
    if (!this.audio) return
    const ms = parseInt(event.currentTarget.dataset.ms || "0", 10)
    this.audio.currentTime = ms / 1000
    this.tick()
  }

  onKeydown(event) {
    if (event.target.matches("input, textarea, select")) return
    if (event.key === "l" || event.key === "L") { this.toggleLines(); return }
    if (event.key === "b" || event.key === "B") { this.toggleBeats(); return }
    if (!this.audio) return
    if (event.key === " ") { event.preventDefault(); this.toggle() }
    if (event.key === "ArrowLeft") { this.audio.currentTime = Math.max(0, this.audio.currentTime - 5); this.tick() }
    if (event.key === "ArrowRight") { this.audio.currentTime = this.audio.currentTime + 5; this.tick() }
  }

  toggleLines() {
    this.linesVisible = !this.linesVisible
    this.linesLayerTargets.forEach((el) => { el.style.display = this.linesVisible ? "" : "none" })
  }

  toggleBeats() {
    this.beatsVisible = !this.beatsVisible
    this.beatsLayerTargets.forEach((el) => { el.style.display = this.beatsVisible ? "" : "none" })
  }

  // ── Frame drag/resize with structural snap ─────────────────────────────
  // pointerdown on a frame block's left/right edge region starts a resize;
  // on the block body starts a move. On release, edges snap to the nearest
  // section/line/beat target within 300ms, and the frame's PATCH form is
  // submitted with ordinal snap metadata.
  startDrag(event) {
    const block = event.currentTarget
    const rect = this.scrubberTarget.getBoundingClientRect()
    const duration = this.durationMs()
    if (!duration) return
    const edge = event.target.dataset.edge
    this.dragging = {
      block,
      mode: edge ? `resize-${edge}` : "move",
      frameId: block.dataset.frameId,
      origIn: parseInt(block.dataset.inMs, 10),
      origOut: parseInt(block.dataset.outMs, 10),
      rect,
      duration
    }
    this.boundDragMove = this.dragMove.bind(this)
    this.boundDragEnd = this.dragEnd.bind(this)
    document.addEventListener("pointermove", this.boundDragMove)
    document.addEventListener("pointerup", this.boundDragEnd, { once: true })
    event.preventDefault()
    event.stopPropagation()
  }

  dragMove(event) {
    if (!this.dragging) return
    const d = this.dragging
    const ratio = Math.min(1, Math.max(0, (event.clientX - d.rect.left) / d.rect.width))
    const ms = Math.round(ratio * d.duration)
    let { origIn, origOut } = d
    if (d.mode === "move") {
      const width = origOut - origIn
      let newIn = Math.min(Math.max(0, ms - Math.round(width / 2)), d.duration - width)
      d.inMs = newIn
      d.outMs = newIn + width
    } else if (d.mode === "resize-left") {
      d.inMs = Math.min(ms, origOut - 500)
      d.outMs = origOut
    } else {
      d.inMs = origIn
      d.outMs = Math.max(ms, origIn + 500)
    }
    const left = (d.inMs / d.duration) * 100
    const width = ((d.outMs - d.inMs) / d.duration) * 100
    d.block.style.left = `${left}%`
    d.block.style.width = `${width}%`
  }

  dragEnd() {
    document.removeEventListener("pointermove", this.boundDragMove)
    const d = this.dragging
    this.dragging = null
    if (!d || d.inMs == null) return

    const snappedIn = this.snapMs(d.inMs)
    const snappedOut = this.snapMs(d.outMs)
    d.inMs = snappedIn.ms
    d.outMs = Math.max(snappedOut.ms, d.inMs + 500)

    const form = document.querySelector(`form[data-frame-form="${d.frameId}"]`)
    if (!form) return
    form.querySelector('input[name="in_ms"]').value = d.inMs
    form.querySelector('input[name="out_ms"]').value = d.outMs
    const snapField = form.querySelector('input[name="snap_json"]')
    if (snapField) {
      snapField.value = JSON.stringify({
        in: snappedIn.target ? { kind: snappedIn.target.kind, ordinal: snappedIn.target.ordinal, edge: snappedIn.target.edge } : { kind: "manual" },
        out: snappedOut.target ? { kind: snappedOut.target.kind, ordinal: snappedOut.target.ordinal, edge: snappedOut.target.edge } : { kind: "manual" }
      })
    }
    form.requestSubmit()
  }

  snapMs(ms) {
    let best = null
    let bestDelta = 301 // snap window in ms
    for (const target of this.snaps) {
      // beats only snap when the beat layer is visible — keeps default
      // snapping coarse and predictable
      if (target.kind === "beat" && !this.beatsVisible) continue
      const delta = Math.abs(target.ms - ms)
      if (delta < bestDelta) { bestDelta = delta; best = target }
    }
    return { ms: best ? best.ms : ms, target: best }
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
    this.splitmsTargets.forEach((input) => { input.value = Math.round(ms) })
    // highlight the active lyric line in the rail
    this.lyricLineTargets.forEach((el) => {
      const start = parseInt(el.dataset.startMs || "0", 10)
      const end = parseInt(el.dataset.endMs || "0", 10)
      el.classList.toggle("active", ms >= start && ms < end)
    })
  }

  // PATCH-on-blur: notes fields autosubmit their form when edited and left.
  autosubmit(event) {
    const field = event.target
    if (!field.matches("textarea, select, input[type=number]")) return
    if (field.value === field.dataset.originalValue) return
    field.closest("form")?.requestSubmit()
  }

  snapshot(event) {
    const field = event.target
    if (field.matches("textarea, select, input[type=number]")) field.dataset.originalValue = field.value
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
