import { Controller } from "@hotwired/stimulus"

// Scene-editor timeline: waveform playback, scrubbing, lyric/beat layer
// toggles (L/B), inline split-at-playhead, click-to-seek lyrics rail,
// frame drag/resize with structural snapping, auto-growing textareas,
// and drag-drop plate upload zones.
export default class extends Controller {
  static targets = [
    "lane", "scrubber", "playhead", "clock", "splitms", "splitForm",
    "linesLayer", "beatsLayer", "linesBtn", "beatsBtn",
    "lyricLine", "tlFrame", "frameCard", "autogrow",
    "transitionSelect", "transitionCustom", "transitionValue",
    "plateModal", "modalImg", "modalTitle", "modalMeta", "modalNeg",
    "modalEditForm", "modalEditPrompt", "modalModel", "modalDerived",
    "modalActivateForm"
  ]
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
    this.selectedFrameId = this.tlFrameTargets[0]?.dataset.frameId || this.frameCardTargets[0]?.dataset.frameId || null
    this.syncSelectedFrame()
    this.growAll()

    if (this.pendingValue) {
      // Safety cap: server-side polling makes "pending" finite, but never
      // trust it absolutely — stop auto-reloading after ~3 minutes so a
      // wedged plate can never loop the UI indefinitely. Persisted across
      // reloads since each reload is a fresh page.
      const key = `sb-reloads:${window.location.pathname}`
      const count = parseInt(sessionStorage.getItem(key) || "0", 10)
      if (count < 36) {
        sessionStorage.setItem(key, String(count + 1))
        this.reloadTimer = setTimeout(() => window.location.reload(), 5000)
      }
    } else {
      sessionStorage.removeItem(`sb-reloads:${window.location.pathname}`)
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

  // ── Playback & Scrubbing ─────────────────────────────────────────────────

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
    this.linesBtnTargets.forEach((btn) => { btn.classList.toggle("active", this.linesVisible) })
  }

  toggleBeats() {
    this.beatsVisible = !this.beatsVisible
    this.beatsLayerTargets.forEach((el) => { el.style.display = this.beatsVisible ? "" : "none" })
    this.beatsBtnTargets.forEach((btn) => { btn.classList.toggle("active", this.beatsVisible) })
  }

  // ── Frame selection & inline split-at-playhead ───────────────────────────

  selectFrame(event) {
    const id = event.currentTarget.dataset.frameId
    if (!id) return
    this.selectedFrameId = id
    this.syncSelectedFrame()
  }

  syncSelectedFrame() {
    this.tlFrameTargets.forEach((el) => {
      el.classList.toggle("selected", el.dataset.frameId === this.selectedFrameId)
    })
    this.frameCardTargets.forEach((el) => {
      el.classList.toggle("selected", el.dataset.frameId === this.selectedFrameId)
    })
    if (this.hasSplitFormTarget && this.selectedFrameId) {
      this.splitFormTarget.action = `/trip/storyboard/frames/${this.selectedFrameId}/split`
    }
  }

  splitAtPlayhead(event) {
    if (!this.hasSplitFormTarget) return
    const ms = this.audio ? Math.round(this.audio.currentTime * 1000) : 0
    // Prefer frame spanning current playhead if one exists
    const underPlayhead = this.tlFrameTargets.find((el) => {
      const i = parseInt(el.dataset.inMs || "0", 10)
      const o = parseInt(el.dataset.outMs || "0", 10)
      return ms > i && ms < o
    })
    const targetId = underPlayhead?.dataset.frameId || this.selectedFrameId
    if (!targetId) return
    this.splitFormTarget.action = `/trip/storyboard/frames/${targetId}/split`
    this.splitmsTargets.forEach((input) => { input.value = ms })
    this.splitFormTarget.requestSubmit()
  }

  // ── Frame drag/resize with structural snap ───────────────────────────────

  startDrag(event) {
    const block = event.currentTarget
    this.selectedFrameId = block.dataset.frameId
    this.syncSelectedFrame()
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
      const newIn = Math.min(Math.max(0, ms - Math.round(width / 2)), d.duration - width)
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
    form.querySelector('input[name="in_ms"]').value = this.fmtTimecode(d.inMs)
    form.querySelector('input[name="out_ms"]').value = this.fmtTimecode(d.outMs)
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
    let bestDelta = 301
    for (const target of this.snaps) {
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
    if (duration > 0) {
      this.playheadTargets.forEach((ph) => { ph.style.left = `${(ms / duration) * 100}%` })
    }
    if (this.hasClockTarget) {
      this.clockTarget.textContent = this.fmtTimecode(Math.round(ms))
    }
    this.splitmsTargets.forEach((input) => { input.value = Math.round(ms) })
    this.lyricLineTargets.forEach((el) => {
      const start = parseInt(el.dataset.startMs || "0", 10)
      const end = parseInt(el.dataset.endMs || "0", 10)
      el.classList.toggle("active", ms >= start && ms < end)
    })
  }

  // ── Auto-grow textareas (no scrollbars, breathing room at bottom) ────────

  growAll() {
    this.autogrowTargets.forEach((el) => this.growElement(el))
  }

  autogrow(event) {
    this.growElement(event.currentTarget)
  }

  growElement(el) {
    el.style.height = "auto"
    const minH = parseInt(el.dataset.minHeight || "72", 10)
    el.style.height = `${Math.max(minH, el.scrollHeight + 22)}px`
  }

  // ── Transition combobox (dropdown + optional custom text) ────────────────

  onTransitionSelect(event) {
    const val = event.currentTarget.value
    if (val === "__custom__") {
      if (this.hasTransitionCustomTarget) {
        this.transitionCustomTarget.style.display = ""
        this.transitionCustomTarget.focus()
      }
      return
    }
    if (this.hasTransitionCustomTarget) {
      this.transitionCustomTarget.style.display = "none"
    }
    if (this.hasTransitionValueTarget) {
      this.transitionValueTarget.value = val
      this.transitionValueTarget.closest("form")?.requestSubmit()
    }
  }

  onTransitionCustomBlur(event) {
    if (!this.hasTransitionValueTarget) return
    const next = event.currentTarget.value.trim()
    if (next && next !== this.transitionValueTarget.value) {
      this.transitionValueTarget.value = next
      this.transitionValueTarget.closest("form")?.requestSubmit()
    }
  }

  // ── Full-size Plate Modal & Prompt Editing ───────────────────────────────

  openPlateModal(event) {
    if (!this.hasPlateModalTarget) return
    const d = event.currentTarget.dataset
    this.modalImgTarget.src = d.plateStreamUrl || ""
    this.modalTitleTarget.textContent = `${d.plateFrmt || "plate"} · ${d.plateStatus || ""}`
    const bits = [
      d.plateModel ? `Model: ${d.plateModel}` : null,
      d.plateDimensions ? `Size: ${d.plateDimensions}` : null,
      d.plateAspect ? `Aspect: ${d.plateAspect}` : null,
      d.plateLyricInfluence ? `Lyrics: ${d.plateLyricInfluence}` : null
    ].filter(Boolean)
    this.modalMetaTarget.textContent = bits.join("  ·  ")
    this.modalNegTarget.textContent = d.plateNegativePrompt || "none"
    this.modalEditFormTarget.action = `/trip/storyboard/frames/${d.plateFrameId}/generate`
    this.modalEditPromptTarget.value = d.platePrompt || ""
    this.growElement(this.modalEditPromptTarget)
    this.modalDerivedTarget.value = d.plateId || ""
    if (d.plateModel && this.modalModelTarget.querySelector(`option[value="${d.plateModel}"]`)) {
      this.modalModelTarget.value = d.plateModel
    }
    if (this.hasModalActivateFormTarget) {
      const isActive = d.plateActive === "true"
      this.modalActivateFormTarget.style.display = isActive ? "none" : ""
      this.modalActivateFormTarget.action = `/trip/storyboard/plates/${d.plateId}/activate`
    }
    this.plateModalTarget.showModal()
  }

  closePlateModal() {
    if (this.hasPlateModalTarget) this.plateModalTarget.close()
  }

  backdropCloseModal(event) {
    if (event.target === this.plateModalTarget) this.closePlateModal()
  }

  // ── Square file drop zone ────────────────────────────────────────────────

  pickFile(event) {
    if (event.target.matches("input[type='file']")) return
    const input = event.currentTarget.querySelector("input[type='file']")
    input?.click()
  }

  submitFile(event) {
    const input = event.currentTarget
    if (input.files && input.files.length > 0) {
      input.closest("form")?.requestSubmit()
    }
  }

  dragOver(event) {
    event.preventDefault()
    event.currentTarget.classList.add("dragover")
  }

  dragLeave(event) {
    event.currentTarget.classList.remove("dragover")
  }

  dropFile(event) {
    event.preventDefault()
    const zone = event.currentTarget
    zone.classList.remove("dragover")
    const files = event.dataTransfer?.files
    if (!files || files.length === 0) return
    const input = zone.querySelector("input[type='file']")
    if (!input) return
    input.files = files
    zone.closest("form")?.requestSubmit()
  }

  // ── PATCH-on-blur for prompt & notes ─────────────────────────────────────

  autosubmit(event) {
    const field = event.target
    if (!field.matches("textarea, select, input[type=number]")) return
    if (field.dataset.noAutosubmit === "true") return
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

  fmtTimecode(ms) {
    const clamped = Math.max(0, ms)
    const totalSec = Math.floor(clamped / 1000)
    const m = Math.floor(totalSec / 60)
    const s = (totalSec % 60).toString().padStart(2, "0")
    const rem = (clamped % 1000).toString().padStart(3, "0")
    return `${m}:${s}.${rem}`
  }
}
