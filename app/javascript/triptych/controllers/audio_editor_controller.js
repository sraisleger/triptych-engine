import { Controller } from "@hotwired/stimulus"

// Audio editor (/trip/audio_editor). Non-destructive: waveform + markers + clips
// + sequencer are metadata; the server only ever writes NEW files via ffmpeg jobs.
// Playback and waveform use Web Audio on the decoded file, so marker placement
// is sample-accurate and independent of the <audio> element's seek granularity.

const BASE = "/trip/audio_editor"
const BLOCK = 256 // samples per peak block
const HANDLE_PX = 7

const h = (tag, props = {}, ...kids) => {
  const e = document.createElement(tag)
  for (const [k, v] of Object.entries(props)) {
    if (v === null || v === undefined || v === false) continue
    if (k === "class") e.className = v
    else if (k === "text") e.textContent = v
    else if (k.startsWith("on")) e.addEventListener(k.slice(2), v)
    else if (k === "draggable") e.setAttribute(k, "true")
    else if (v === true) e.setAttribute(k, "")
    else e.setAttribute(k, v)
  }
  for (const kid of kids.flat()) if (kid != null) e.append(kid)
  return e
}

const fmt = (t) => {
  t = Math.max(0, t || 0)
  const m = Math.floor(t / 60)
  const s = t - m * 60
  return `${String(m).padStart(2, "0")}:${s.toFixed(3).padStart(6, "0")}`
}
const dur = (t) => (t >= 60 ? `${Math.floor(t / 60)}:${String(Math.round(t % 60)).padStart(2, "0")}` : `${t.toFixed(1)}s`)
const parseTime = (str) => {
  const s = String(str).trim()
  if (s.includes(":")) {
    const [m, rest] = s.split(":")
    const v = Number(m) * 60 + Number(rest)
    return Number.isFinite(v) ? v : null
  }
  const v = Number(s)
  return Number.isFinite(v) ? v : null
}
const clamp = (v, lo, hi) => Math.min(hi, Math.max(lo, v))

export default class extends Controller {
  static targets = [
    "flash", "dropzone", "libQuery", "libResults", "sources", "clips", "sourceName", "sourceMeta", "clock", "selReadout",
    "waveEmpty", "waveArea", "waveBox", "wave", "overview", "playBtn", "loop", "snap", "zoom", "zoomReadout",
    "markerList", "markerHint", "seqSelect", "seqName", "crossfade", "format", "previewBtn", "track", "seqTotal",
    "diskNote", "renders"
  ]
  static values = { token: String, state: Object }

  connect() {
    const s = this.stateValue
    this.sources = s.sources || []
    this.clips = s.clips || []
    this.sequences = s.sequences || []
    this.renders = s.renders || []
    this.lanes = s.lanes || []
    this.freeMb = s.free_mb
    this.buffers = new Map()
    this.peaks = new Map()
    this.current = null
    this.view = { start: 0, pps: 50 }
    this.playhead = 0
    this.sel = null
    this.selMarker = null
    this.active = null
    this.drag = null
    this.timers = {}
    this.pollTimers = new Map()

    this.onKey = (e) => this.keydown(e)
    document.addEventListener("keydown", this.onKey)
    this.ro = new ResizeObserver(() => this.resizeCanvases())
    this.ro.observe(this.waveBoxTarget)
    this.ro.observe(this.overviewTarget)

    const wave = this.waveTarget
    wave.addEventListener("pointerdown", (e) => this.wavePointerDown(e))
    wave.addEventListener("pointermove", (e) => this.wavePointerMove(e))
    wave.addEventListener("pointerup", (e) => this.wavePointerUp(e))
    wave.addEventListener("pointercancel", (e) => this.wavePointerUp(e))
    wave.addEventListener("dblclick", (e) => this.waveDblClick(e))
    wave.addEventListener("wheel", (e) => this.waveWheel(e), { passive: false })
    const ov = this.overviewTarget
    ov.addEventListener("pointerdown", (e) => this.overviewPointer(e, true))
    ov.addEventListener("pointermove", (e) => this.overviewPointer(e, false))
    ov.addEventListener("pointerup", () => { this.ovDrag = false })

    this.renderSources()
    this.renderClips()
    this.renderRenders()
    this.renderSequenceSelect()
    this.renderTrack()
    this.renderDisk()
    this.renders.filter((r) => !["done", "failed"].includes(r.status)).forEach((r) => this.pollRender(r.id))
    if (this.sources.length) this.selectSource(this.sources[0].id)
  }

  disconnect() {
    document.removeEventListener("keydown", this.onKey)
    this.ro?.disconnect()
    this.stopAll()
    this.pollTimers.forEach((t) => clearTimeout(t))
    Object.values(this.timers).forEach((t) => clearTimeout(t))
  }

  // ---------------------------------------------------------------- plumbing

  async api(method, path, body) {
    const opts = { method, headers: { "X-CSRF-Token": this.tokenValue, Accept: "application/json" } }
    if (body instanceof FormData) opts.body = body
    else if (body !== undefined) {
      opts.headers["Content-Type"] = "application/json"
      opts.body = JSON.stringify(body)
    }
    const res = await fetch(BASE + path, opts)
    if (res.status === 204) return null
    const json = await res.json().catch(() => ({}))
    if (!res.ok) throw new Error(json.error || `request failed (${res.status})`)
    return json
  }

  flash(msg, isError = false) {
    const f = this.flashTarget
    f.textContent = msg
    f.classList.toggle("error", isError)
    f.hidden = false
    clearTimeout(this.timers.flash)
    if (!isError) this.timers.flash = setTimeout(() => { f.hidden = true }, 6000)
  }

  debounce(key, ms, fn) {
    clearTimeout(this.timers[key])
    this.timers[key] = setTimeout(fn, ms)
  }

  ctx() {
    if (!this._ctx) this._ctx = new (window.AudioContext || window.webkitAudioContext)()
    return this._ctx
  }

  get source() { return this.sources.find((s) => s.id === this.current) }
  get buffer() { return this.buffers.get(this.current) }
  sourceById(id) { return this.sources.find((s) => s.id === id) }
  clipById(id) { return this.clips.find((c) => c.id === id) }
  get seq() { return this.sequences.find((s) => s.id === this.seqId) }

  // ----------------------------------------------------------------- sources

  renderSources() {
    const ul = this.sourcesTarget
    ul.replaceChildren()
    if (!this.sources.length) ul.append(h("li", { class: "empty", text: "No sources yet — upload audio or add a library track." }))
    for (const s of this.sources) {
      const row = h("li", {
        class: `row${s.id === this.current ? " active" : ""}${s.present ? "" : " missing"}`, draggable: true, tabindex: 0,
        title: s.present ? "Click to edit. Drag onto the sequence to add the whole file." : "Audio file is missing on disk",
        onclick: () => this.selectSource(s.id),
        onkeydown: (e) => { if (e.key === "Enter") this.selectSource(s.id) },
        ondragstart: (e) => { e.dataTransfer.setData("application/x-ae-source", s.id); e.dataTransfer.effectAllowed = "copy" }
      },
      h("span", { class: "stack" }, h("span", { class: "ttl", text: s.name }),
        h("span", { class: "sub", text: `${dur(s.duration_sec)} · ${s.markers.length} markers` })),
      h("span", { class: `tag${s.origin === "render" ? " render" : ""}`, text: s.origin }),
      h("button", { class: "icon-btn danger", type: "button", title: "Remove from editor (the audio file is kept on disk)", "aria-label": `Remove ${s.name}`,
        onclick: (e) => { e.stopPropagation(); this.removeSource(s.id) }, text: "×" }))
      ul.append(row)
    }
  }

  async removeSource(id) {
    const s = this.sourceById(id)
    if (!confirm(`Remove "${s.name}" from the editor?\n\nThe audio file stays on disk; its clips are left in place.`)) return
    try {
      await this.api("DELETE", `/sources/${id}`)
      this.sources = this.sources.filter((x) => x.id !== id)
      if (this.current === id) { this.stopAll(); this.current = null; this.showWave() }
      this.renderSources()
    } catch (e) { this.flash(e.message, true) }
  }

  async selectSource(id) {
    const s = this.sourceById(id)
    if (!s) return
    this.stopAll()
    this.current = id
    this.sel = null
    this.selMarker = null
    this.playhead = 0
    this.renderSources()
    this.sourceNameTarget.value = s.name
    this.sourceNameTarget.disabled = false
    this.sourceMetaTarget.textContent = "loading audio…"
    this.showWave()
    try {
      await this.loadBuffer(id)
    } catch (e) {
      this.sourceMetaTarget.textContent = ""
      return this.flash(`Could not load ${s.name}: ${e.message}`, true)
    }
    if (this.current !== id) return
    this.sourceMetaTarget.textContent = `${dur(s.duration_sec)} · ${this.buffer.sampleRate} Hz · ${this.buffer.numberOfChannels} ch`
    this.resizeCanvases()
    this.zoomFit()
    this.renderMarkers()
  }

  async loadBuffer(id) {
    if (this.buffers.has(id)) return this.buffers.get(id)
    const res = await fetch(`${BASE}/sources/${id}/audio`)
    if (!res.ok) throw new Error(`audio unavailable (${res.status})`)
    const buf = await this.ctx().decodeAudioData(await res.arrayBuffer())
    this.buffers.set(id, buf)
    this.peaks.set(id, this.buildPeaks(buf))
    return buf
  }

  buildPeaks(buf) {
    const n = Math.ceil(buf.length / BLOCK)
    const mins = new Float32Array(n).fill(1)
    const maxs = new Float32Array(n).fill(-1)
    for (let c = 0; c < buf.numberOfChannels; c++) {
      const d = buf.getChannelData(c)
      for (let b = 0; b < n; b++) {
        const end = Math.min(d.length, (b + 1) * BLOCK)
        let lo = mins[b], hi = maxs[b]
        for (let i = b * BLOCK; i < end; i++) { const v = d[i]; if (v < lo) lo = v; if (v > hi) hi = v }
        mins[b] = lo; maxs[b] = hi
      }
    }
    return { mins, maxs }
  }

  showWave() {
    const has = !!this.current
    this.waveEmptyTarget.hidden = has
    this.waveAreaTarget.hidden = !has
    if (!has) {
      this.sourceNameTarget.value = ""
      this.sourceNameTarget.disabled = true
      this.sourceMetaTarget.textContent = ""
      this.markerListTarget.replaceChildren()
    }
  }

  async renameSource() {
    const s = this.source
    if (!s) return
    const name = this.sourceNameTarget.value.trim()
    if (!name) { this.sourceNameTarget.value = s.name; return }
    try {
      Object.assign(s, await this.api("PATCH", `/sources/${s.id}`, { name }))
      this.renderSources()
      this.renderClips()
    } catch (e) { this.flash(e.message, true) }
  }

  // ----------------------------------------------------------------- uploads

  uploadDragOver(e) { e.preventDefault(); this.dropzoneTarget.classList.add("over") }
  uploadDragLeave() { this.dropzoneTarget.classList.remove("over") }
  uploadDrop(e) {
    e.preventDefault()
    this.dropzoneTarget.classList.remove("over")
    this.uploadFiles([...e.dataTransfer.files])
  }
  uploadPicked(e) { this.uploadFiles([...e.target.files]); e.target.value = "" }

  async uploadFiles(files) {
    let last = null
    for (const file of files) {
      this.flash(`Uploading ${file.name}…`)
      try {
        const fd = new FormData()
        fd.append("audio", file)
        last = await this.api("POST", "/sources", fd)
        this.sources.unshift(last)
        this.renderSources()
      } catch (e) { this.flash(`${file.name}: ${e.message}`, true) }
    }
    if (last) { this.flash(`Added ${last.name}`); this.selectSource(last.id) }
    this.refreshDisk()
  }

  searchLibrary() {
    this.debounce("lib", 250, async () => {
      const q = this.libQueryTarget.value.trim()
      const ul = this.libResultsTarget
      if (!q) return ul.replaceChildren()
      try {
        const rows = await this.api("GET", `/library?q=${encodeURIComponent(q)}`)
        ul.replaceChildren(...(rows.length ? rows.map((r) => h("li", { class: "row" },
          h("span", { class: "stack" }, h("span", { class: "ttl", text: r.title }), h("span", { class: "sub", text: r.file })),
          h("button", { class: "btn small", type: "button", text: "Add", onclick: () => this.addLibrary(r.id) })))
          : [h("li", { class: "empty", text: "No matching library tracks." })]))
      } catch (e) { this.flash(e.message, true) }
    })
  }

  async addLibrary(profileId) {
    try {
      const s = await this.api("POST", "/sources", { audio_profile_id: profileId })
      if (!this.sourceById(s.id)) this.sources.unshift(s)
      this.libQueryTarget.value = ""
      this.libResultsTarget.replaceChildren()
      this.renderSources()
      this.selectSource(s.id)
    } catch (e) { this.flash(e.message, true) }
  }

  // ----------------------------------------------------------------- waveform

  resizeCanvases() {
    const dpr = window.devicePixelRatio || 1
    for (const c of [this.waveTarget, this.overviewTarget]) {
      const w = c.clientWidth, hgt = c.clientHeight
      if (!w || !hgt) continue
      if (c.width !== Math.round(w * dpr) || c.height !== Math.round(hgt * dpr)) {
        c.width = Math.round(w * dpr)
        c.height = Math.round(hgt * dpr)
      }
    }
    if (this.buffer) { this.clampView(); this.draw() }
  }

  get width() { return this.waveTarget.clientWidth || 1 }
  get duration() { return this.buffer ? this.buffer.duration : 0 }
  get fitPps() { return this.width / Math.max(this.duration, 0.001) }
  get maxPps() { return Math.max(this.fitPps, (this.buffer?.sampleRate || 44100) * 0.5) }
  tOfX(x) { return this.view.start + x / this.view.pps }
  xOfT(t) { return (t - this.view.start) * this.view.pps }

  clampView() {
    this.view.pps = clamp(this.view.pps, this.fitPps, this.maxPps)
    this.view.start = clamp(this.view.start, 0, Math.max(0, this.duration - this.width / this.view.pps))
  }

  zoomTo(pps, anchorT = null, anchorX = null) {
    if (!this.buffer) return
    const t = anchorT ?? this.tOfX(this.width / 2)
    const x = anchorX ?? this.width / 2
    this.view.pps = pps
    this.view.start = t - x / pps
    this.clampView()
    this.syncZoomUi()
    this.draw()
  }
  zoomIn() { this.zoomTo(this.view.pps * 1.6, this.anchorForButtons()) }
  zoomOut() { this.zoomTo(this.view.pps / 1.6, this.anchorForButtons()) }
  anchorForButtons() {
    if (this.playing()) return this.playhead
    return this.playhead >= this.view.start && this.playhead <= this.tOfX(this.width) ? this.playhead : null
  }
  zoomFit() { if (this.buffer) { this.view.start = 0; this.zoomTo(this.fitPps, 0, 0) } }
  zoomSlider() {
    if (!this.buffer) return
    const f = Number(this.zoomTarget.value) / 1000
    const pps = this.fitPps * Math.pow(this.maxPps / this.fitPps, f)
    const t = this.playhead >= this.view.start && this.playhead <= this.tOfX(this.width) ? this.playhead : this.tOfX(this.width / 2)
    this.zoomTo(pps, t, this.playhead === t ? this.xOfT(t) : this.width / 2)
  }
  syncZoomUi() {
    const span = Math.log(this.maxPps / this.fitPps)
    this.zoomTarget.value = span > 0 ? Math.round((Math.log(this.view.pps / this.fitPps) / span) * 1000) : 0
    const visible = this.width / this.view.pps
    this.zoomReadoutTarget.textContent = visible >= 1 ? `${visible.toFixed(1)} s in view` : `${(visible * 1000).toFixed(0)} ms in view`
  }

  waveWheel(e) {
    if (!this.buffer) return
    e.preventDefault()
    if (e.ctrlKey || e.metaKey) {
      const x = e.offsetX
      this.zoomTo(this.view.pps * Math.exp(-e.deltaY * 0.0025), this.tOfX(x), x)
    } else {
      const d = Math.abs(e.deltaX) > Math.abs(e.deltaY) ? e.deltaX : e.deltaY
      this.view.start += d / this.view.pps
      this.clampView()
      this.draw()
    }
  }

  overviewPointer(e, down) {
    if (!this.buffer) return
    if (down) { this.ovDrag = true; this.overviewTarget.setPointerCapture(e.pointerId) }
    if (!this.ovDrag) return
    const frac = e.offsetX / this.overviewTarget.clientWidth
    const visible = this.width / this.view.pps
    this.view.start = frac * this.duration - visible / 2
    this.clampView()
    this.draw()
  }

  niceStep(pps) {
    const steps = [0.001, 0.002, 0.005, 0.01, 0.02, 0.05, 0.1, 0.2, 0.5, 1, 2, 5, 10, 15, 30, 60, 120, 300, 600]
    return steps.find((s) => s * pps >= 90) || 600
  }

  draw() {
    if (!this.buffer) return
    this.drawMain()
    this.drawOverview()
    this.clockTarget.textContent = fmt(this.playhead)
    this.selReadoutTarget.textContent = this.sel
      ? `sel ${fmt(this.sel.a)} → ${fmt(this.sel.b)}  (${(this.sel.b - this.sel.a).toFixed(3)}s)` : ""
  }

  columnPeaks(pk, buf, s0, s1) {
    let lo = 1, hi = -1
    if (s1 - s0 >= BLOCK * 2) {
      const b0 = Math.floor(s0 / BLOCK), b1 = Math.min(pk.mins.length - 1, Math.floor(s1 / BLOCK))
      for (let b = b0; b <= b1; b++) { if (pk.mins[b] < lo) lo = pk.mins[b]; if (pk.maxs[b] > hi) hi = pk.maxs[b] }
    } else {
      for (let c = 0; c < buf.numberOfChannels; c++) {
        const d = buf.getChannelData(c)
        const end = Math.min(d.length - 1, s1)
        for (let i = Math.max(0, s0); i <= end; i++) { const v = d[i]; if (v < lo) lo = v; if (v > hi) hi = v }
      }
    }
    return lo > hi ? null : [lo, hi]
  }

  paintPeaks(g, w, hgt, tStart, pps, color) {
    const buf = this.buffer, pk = this.peaks.get(this.current), sr = buf.sampleRate
    const mid = hgt / 2, amp = mid * 0.92
    g.fillStyle = color
    let prev = null
    for (let x = 0; x < w; x++) {
      const s0 = Math.floor((tStart + x / pps) * sr)
      if (s0 >= buf.length) break
      let s1 = Math.max(s0, Math.ceil((tStart + (x + 1) / pps) * sr))
      let r = this.columnPeaks(pk, buf, s0, s1)
      if (!r) continue
      let [lo, hi] = r
      if (prev !== null && pps > sr * 0.25) { lo = Math.min(lo, prev); hi = Math.max(hi, prev) } // connect samples when zoomed to sample level
      prev = r[0] + (r[1] - r[0]) / 2
      const y0 = mid - hi * amp, y1 = mid - lo * amp
      g.fillRect(x, y0, 1, Math.max(1, y1 - y0))
    }
  }

  drawMain() {
    const c = this.waveTarget, dpr = c.width / c.clientWidth
    const g = c.getContext("2d")
    g.setTransform(dpr, 0, 0, dpr, 0, 0)
    const w = c.clientWidth, hgt = c.clientHeight
    g.clearRect(0, 0, w, hgt)

    const step = this.niceStep(this.view.pps)
    g.font = "10px 'IBM Plex Mono', monospace"
    g.textBaseline = "top"
    for (let t = Math.ceil(this.view.start / step) * step; t < this.tOfX(w); t += step) {
      const x = Math.round(this.xOfT(t)) + 0.5
      g.fillStyle = "rgba(232,244,255,0.09)"
      g.fillRect(x, 0, 1, hgt)
      g.fillStyle = "rgba(232,244,255,0.62)"
      g.fillText(step < 1 ? t.toFixed(3) : fmt(t).slice(0, -4), x + 4, 3)
    }
    g.fillStyle = "rgba(232,244,255,0.12)"
    g.fillRect(0, hgt / 2, w, 1)

    if (this.sel) {
      const xa = this.xOfT(this.sel.a), xb = this.xOfT(this.sel.b)
      g.fillStyle = "rgba(255,180,94,0.16)"
      g.fillRect(xa, 0, xb - xa, hgt)
      g.fillStyle = "#ffb45e"
      g.fillRect(xa, 0, 1.5, hgt)
      g.fillRect(xb - 1.5, 0, 1.5, hgt)
    }

    this.paintPeaks(g, w, hgt, this.view.start, this.view.pps, "#6f8fe0")

    this.markers.forEach((m, i) => {
      const x = Math.round(this.xOfT(m.t)) + 0.5
      if (x < -20 || x > w + 20) return
      const on = m.id === this.selMarker
      g.fillStyle = on ? "#ffffff" : "#ffb45e"
      g.fillRect(x - (on ? 1 : 0), 0, on ? 3 : 1, hgt)
      g.beginPath(); g.moveTo(x - 6, hgt); g.lineTo(x + 6, hgt); g.lineTo(x, hgt - 9); g.closePath(); g.fill()
      g.fillStyle = on ? "#ffffff" : "#ffb45e"
      g.fillText(String(i + 1) + (m.label ? ` ${m.label}` : ""), x + 5, hgt - 22)
    })

    const px = this.xOfT(this.playhead)
    if (px >= 0 && px <= w) { g.fillStyle = "#e8f4ff"; g.fillRect(Math.round(px), 0, 1, hgt) }
  }

  drawOverview() {
    const c = this.overviewTarget, dpr = c.width / c.clientWidth
    const g = c.getContext("2d")
    g.setTransform(dpr, 0, 0, dpr, 0, 0)
    const w = c.clientWidth, hgt = c.clientHeight
    g.clearRect(0, 0, w, hgt)
    this.paintPeaks(g, w, hgt, 0, w / this.duration, "#3f527f")
    g.fillStyle = "#ffb45e"
    for (const m of this.markers) g.fillRect(Math.round((m.t / this.duration) * w), 0, 1, hgt)
    const x0 = (this.view.start / this.duration) * w, x1 = ((this.view.start + this.width / this.view.pps) / this.duration) * w
    g.fillStyle = "rgba(232,244,255,0.14)"
    g.fillRect(x0, 0, Math.max(2, x1 - x0), hgt)
    g.fillStyle = "#e8f4ff"
    g.fillRect(Math.round((this.playhead / this.duration) * w), 0, 1, hgt)
  }

  // --------------------------------------------------------- pointer / marker

  get markers() { return this.source ? this.source.markers : [] }

  hit(x) {
    const m = this.markers.find((mk) => Math.abs(this.xOfT(mk.t) - x) <= HANDLE_PX)
    if (m) return { kind: "marker", marker: m }
    if (this.sel) {
      if (Math.abs(this.xOfT(this.sel.a) - x) <= HANDLE_PX) return { kind: "edge", edge: "a" }
      if (Math.abs(this.xOfT(this.sel.b) - x) <= HANDLE_PX) return { kind: "edge", edge: "b" }
    }
    return null
  }

  snapZero(t) {
    const buf = this.buffer
    if (!buf || !this.snapTarget.checked) return t
    const d = buf.getChannelData(0), sr = buf.sampleRate
    const centre = clamp(Math.round(t * sr), 1, d.length - 2)
    const win = Math.round(sr * 0.005)
    let best = null
    for (let o = 0; o <= win; o++) {
      for (const i of o === 0 ? [centre] : [centre - o, centre + o]) {
        if (i < 0 || i >= d.length - 1) continue
        if (d[i] === 0 || d[i] * d[i + 1] < 0) {
          best = Math.abs(d[i]) <= Math.abs(d[i + 1]) ? i : i + 1
          break
        }
      }
      if (best !== null) break
    }
    return best === null ? t : best / sr
  }

  wavePointerDown(e) {
    if (!this.buffer || e.button !== 0) return
    this.waveTarget.focus()
    this.waveTarget.setPointerCapture(e.pointerId)
    const x = e.offsetX, hit = this.hit(x)
    if (hit?.kind === "marker") {
      this.selMarker = hit.marker.id
      this.drag = { kind: "marker", marker: hit.marker }
      this.renderMarkers()
    } else if (hit?.kind === "edge") {
      this.drag = { kind: "edge", edge: hit.edge }
    } else {
      this.drag = { kind: "select", x0: x, t0: clamp(this.tOfX(x), 0, this.duration), moved: false }
    }
    this.draw()
  }

  wavePointerMove(e) {
    if (!this.buffer) return
    const x = e.offsetX
    if (!this.drag) {
      this.waveTarget.style.cursor = this.hit(x) ? "ew-resize" : "crosshair"
      return
    }
    const t = clamp(this.tOfX(x), 0, this.duration)
    const d = this.drag
    if (d.kind === "marker") {
      d.marker.t = +(e.altKey ? t : this.snapZero(t)).toFixed(4)
      this.markers.sort((a, b) => a.t - b.t)
      this.renderMarkers()
    } else if (d.kind === "edge") {
      this.sel[d.edge] = t
      if (this.sel.a > this.sel.b) { [this.sel.a, this.sel.b] = [this.sel.b, this.sel.a]; d.edge = d.edge === "a" ? "b" : "a" }
    } else if (d.kind === "select") {
      if (!d.moved && Math.abs(x - d.x0) < 3) return
      d.moved = true
      this.sel = { a: Math.min(d.t0, t), b: Math.max(d.t0, t) }
    }
    this.draw()
  }

  wavePointerUp(e) {
    const d = this.drag
    this.drag = null
    if (!d || !this.buffer) return
    if (d.kind === "marker") this.saveMarkers()
    else if (d.kind === "select" && !d.moved) {
      this.sel = null
      this.selMarker = null
      this.seekTo(clamp(this.tOfX(e.offsetX), 0, this.duration))
      this.renderMarkers()
    } else if (this.sel) {
      this.sel.a = this.snapZero(this.sel.a)
      this.sel.b = this.snapZero(this.sel.b)
      if (this.sel.b - this.sel.a < 0.005) this.sel = null
    }
    this.draw()
  }

  waveDblClick(e) {
    if (!this.buffer) return
    const t = this.tOfX(e.offsetX)
    const pts = [0, ...this.markers.map((m) => m.t), this.duration]
    for (let i = 0; i < pts.length - 1; i++) {
      if (t >= pts[i] && t <= pts[i + 1]) { this.sel = { a: pts[i], b: pts[i + 1] }; break }
    }
    this.draw()
  }

  addMarker() {
    if (!this.source || !this.buffer) return
    const t = +clamp(this.playing() ? this.snapZero(this.playhead) : this.snapZero(this.playhead), 0, this.duration).toFixed(4)
    if (this.markers.some((m) => Math.abs(m.t - t) < 0.001)) return this.flash("A marker is already there.")
    const m = { id: Math.random().toString(16).slice(2, 10), t, label: "" }
    this.source.markers.push(m)
    this.source.markers.sort((a, b) => a.t - b.t)
    this.selMarker = m.id
    this.renderMarkers()
    this.saveMarkers()
    this.draw()
  }

  deleteMarker() {
    if (!this.source || !this.selMarker) return
    this.source.markers = this.source.markers.filter((m) => m.id !== this.selMarker)
    this.selMarker = null
    this.renderMarkers()
    this.saveMarkers()
    this.draw()
  }

  nudge(delta) {
    const m = this.markers.find((x) => x.id === this.selMarker)
    if (!m) return false
    m.t = +clamp(m.t + delta, 0, this.duration).toFixed(4)
    this.markers.sort((a, b) => a.t - b.t)
    this.renderMarkers()
    this.saveMarkers()
    this.revealT(m.t)
    this.draw()
    return true
  }

  saveMarkers() {
    const s = this.source
    if (!s) return
    s.markers.sort((a, b) => a.t - b.t)
    this.renderSources()
    this.debounce(`markers-${s.id}`, 300, async () => {
      try { await this.api("PATCH", `/sources/${s.id}`, { markers: s.markers }) } catch (e) { this.flash(`Markers not saved: ${e.message}`, true) }
    })
  }

  renderMarkers() {
    const ul = this.markerListTarget
    ul.replaceChildren()
    this.markerHintTarget.hidden = this.markers.length > 0
    this.markers.forEach((m, i) => {
      const time = h("input", { type: "text", value: fmt(m.t), "aria-label": `Marker ${i + 1} time`, inputmode: "decimal",
        onchange: (e) => {
          const v = parseTime(e.target.value)
          if (v === null) { e.target.value = fmt(m.t); return }
          m.t = +clamp(v, 0, this.duration).toFixed(4)
          this.renderMarkers(); this.saveMarkers(); this.draw()
        } })
      ul.append(h("li", { class: `marker${m.id === this.selMarker ? " active" : ""}` },
        h("span", { class: "idx", text: String(i + 1) }), time,
        h("input", { class: "lbl", type: "text", value: m.label || "", placeholder: "label", "aria-label": `Marker ${i + 1} label`, maxlength: 60,
          onchange: (e) => { m.label = e.target.value; this.saveMarkers(); this.draw() } }),
        h("button", { class: "icon-btn", type: "button", title: "Select and jump to this marker", "aria-label": `Go to marker ${i + 1}`, text: "⇥",
          onclick: () => { this.selMarker = m.id; this.seekTo(m.t); this.revealT(m.t); this.renderMarkers() } }),
        h("button", { class: "icon-btn danger", type: "button", "aria-label": `Delete marker ${i + 1}`, text: "×",
          onclick: () => { this.selMarker = m.id; this.deleteMarker() } })))
    })
  }

  revealT(t) {
    const w = this.width / this.view.pps
    if (t < this.view.start || t > this.view.start + w) { this.view.start = t - w * 0.1; this.clampView() }
  }

  // ------------------------------------------------------------------ clips

  async clipSelection() {
    if (!this.source) return
    if (!this.sel) return this.flash("Drag across the waveform to select a region first (or double-click between two markers).", true)
    try {
      const c = await this.api("POST", "/clips", { source_id: this.source.id, in: this.sel.a, out: this.sel.b })
      this.clips.push(c)
      this.renderClips()
      this.flash(`Clip saved: ${c.name} (${dur(c.duration)}). Drag it into the sequence.`)
    } catch (e) { this.flash(e.message, true) }
  }

  async splitAtMarkers(render = false) {
    if (!this.source) return
    try {
      const res = await this.api("POST", `/sources/${this.source.id}/split`, { render, format: this.formatTarget.value })
      this.clips.push(...res.clips)
      this.renderClips()
      this.flash(render ? `Split into ${res.clips.length} clips — rendering new files…` : `Split into ${res.clips.length} clips.`)
      if (res.render) this.trackRender(res.render)
    } catch (e) { this.flash(e.message, true) }
  }
  splitAndRender() { return this.splitAtMarkers(true) }

  renderClips() {
    const ul = this.clipsTarget
    ul.replaceChildren()
    if (!this.clips.length) ul.append(h("li", { class: "empty", text: "No clips yet. Select a region and press C, or split at markers." }))
    for (const c of this.clips) {
      const src = this.sourceById(c.source_id)
      ul.append(h("li", {
        class: "row clip-row", draggable: true, title: "Drag into the sequence",
        ondragstart: (e) => { e.dataTransfer.setData("application/x-ae-clip", c.id); e.dataTransfer.effectAllowed = "copy"; e.currentTarget.classList.add("dragging") },
        ondragend: (e) => e.currentTarget.classList.remove("dragging")
      },
      h("button", { class: "icon-btn", type: "button", title: "Audition", "aria-label": `Audition ${c.name}`, text: "▶", onclick: () => this.auditionClip(c) }),
      h("span", { class: "stack", ondblclick: () => this.renameClip(c) }, h("span", { class: "ttl", text: c.name, title: "Double-click to rename" }),
        h("span", { class: "sub", text: `${src ? src.name : "missing source"} · ${fmt(c.in)} → ${fmt(c.out)} · ${dur(c.duration)}` })),
      h("button", { class: "icon-btn", type: "button", title: "Append to sequence", "aria-label": `Add ${c.name} to sequence`, text: "+", onclick: () => this.addToSequence(c.id) }),
      h("button", { class: "icon-btn", type: "button", title: "Render this clip to a new audio file", "aria-label": `Render ${c.name} to a file`, text: "⤓", onclick: () => this.renderClip(c) }),
      h("button", { class: "icon-btn danger", type: "button", title: "Delete clip (audio untouched)", "aria-label": `Delete ${c.name}`, text: "×", onclick: () => this.deleteClip(c) })))
    }
  }

  async renameClip(c) {
    const name = prompt("Clip name", c.name)?.trim()
    if (!name || name === c.name) return
    try { Object.assign(c, await this.api("PATCH", `/clips/${c.id}`, { name })); this.renderClips(); this.renderTrack() } catch (e) { this.flash(e.message, true) }
  }

  async deleteClip(c) {
    try {
      await this.api("DELETE", `/clips/${c.id}`)
      this.clips = this.clips.filter((x) => x.id !== c.id)
      for (const s of this.sequences) s.items = s.items.filter((i) => i.clip_id !== c.id)
      this.renderClips(); this.renderTrack()
      if (this.seq) this.queueSequenceSave()
    } catch (e) { this.flash(e.message, true) }
  }

  async renderClip(c) {
    try {
      const r = await this.api("POST", "/renders", { clip_ids: [c.id], format: this.formatTarget.value })
      this.trackRender(r)
      this.flash(`Rendering ${c.name} to a new file…`)
    } catch (e) { this.flash(e.message, true) }
  }

  // --------------------------------------------------------------- playback

  playing() { return this.active?.kind === "wave" }

  stopAll() {
    const a = this.active
    this.active = null
    if (a) {
      cancelAnimationFrame(a.raf)
      a.nodes.forEach((n) => { try { n.onended = null; n.stop() } catch (_) { /* already stopped */ } })
      a.gains?.forEach((n) => n.disconnect())
    }
    if (this.hasPlayBtnTarget) this.playBtnTarget.textContent = "Play"
    if (this.hasPreviewBtnTarget) this.previewBtnTarget.textContent = "Preview"
    this.trackTarget?.querySelectorAll(".block.playing").forEach((b) => b.classList.remove("playing"))
  }

  seekTo(t) {
    this.playhead = t
    if (this.playing()) this.playFrom(t)
    this.draw()
  }

  togglePlay() {
    if (!this.buffer) return
    if (this.playing()) { const t = this.playhead; this.stopAll(); this.playhead = t; this.draw(); return }
    if (this.sel && this.loopTarget.checked) return this.playFrom(this.sel.a, this.sel.b, true)
    this.playFrom(this.playhead >= this.duration - 0.01 ? 0 : this.playhead)
  }

  playSelection() {
    if (!this.buffer) return
    if (!this.sel) return this.flash("Select a region first.", true)
    this.playFrom(this.sel.a, this.sel.b, this.loopTarget.checked)
  }

  loopChanged() { if (this.playing()) { const t = this.playhead; this.playFrom(t) } }

  playFrom(t, end = null, loop = false) {
    this.stopAll()
    const ctx = this.ctx()
    ctx.resume()
    const node = ctx.createBufferSource()
    node.buffer = this.buffer
    node.connect(ctx.destination)
    if (loop && end) { node.loop = true; node.loopStart = t; node.loopEnd = end }
    const t0 = ctx.currentTime
    const run = { kind: "wave", nodes: [node], raf: 0 }
    this.active = run
    node.onended = () => { if (this.active === run) { const p = end ?? this.duration; this.stopAll(); this.playhead = p; this.draw() } }
    node.start(0, t, loop || !end ? undefined : end - t)
    this.playBtnTarget.textContent = "Pause"
    const latency = ctx.outputLatency || ctx.baseLatency || 0
    const tick = () => {
      if (this.active !== run) return
      let pos = t + (ctx.currentTime - t0) - latency
      if (loop && end) pos = t + (((pos - t) % (end - t)) + (end - t)) % (end - t)
      this.playhead = clamp(pos, 0, this.duration)
      const r = this.tOfX(this.width * 0.92)
      if (this.playhead > r || this.playhead < this.view.start) { this.view.start = this.playhead - (this.width * 0.08) / this.view.pps; this.clampView() }
      this.draw()
      run.raf = requestAnimationFrame(tick)
    }
    run.raf = requestAnimationFrame(tick)
  }

  async auditionClip(c) {
    try {
      this.stopAll()
      const buf = await this.loadBuffer(c.source_id)
      const ctx = this.ctx()
      await ctx.resume()
      const node = ctx.createBufferSource()
      node.buffer = buf
      node.connect(ctx.destination)
      const run = { kind: "clip", nodes: [node], raf: 0 }
      this.active = run
      node.onended = () => { if (this.active === run) this.stopAll() }
      node.start(0, c.in, c.out - c.in)
    } catch (e) { this.flash(`Cannot audition: ${e.message}`, true) }
  }

  // ------------------------------------------------------------- sequencing

  renderSequenceSelect() {
    if (!this.seqId || !this.seq) this.seqId = this.sequences[0]?.id
    this.seqSelectTarget.replaceChildren(...this.sequences.map((s) => h("option", { value: s.id, text: s.name, selected: s.id === this.seqId })))
    this.seqNameTarget.value = this.seq?.name || ""
    this.seqNameTarget.disabled = !this.seq
    this.crossfadeTarget.value = this.seq?.crossfade_sec ?? 0
  }

  selectSequence() { this.stopAll(); this.seqId = this.seqSelectTarget.value; this.renderSequenceSelect(); this.renderTrack() }

  async newSequence() {
    try {
      const s = await this.api("POST", "/sequences", { name: prompt("Sequence name", `sequence ${this.sequences.length + 1}`)?.trim() || undefined })
      this.sequences.push(s)
      this.seqId = s.id
      this.renderSequenceSelect()
      this.renderTrack()
    } catch (e) { this.flash(e.message, true) }
  }

  async deleteSequence() {
    const s = this.seq
    if (!s || !confirm(`Delete sequence "${s.name}"? Clips and rendered audio are kept.`)) return
    try {
      await this.api("DELETE", `/sequences/${s.id}`)
      this.sequences = this.sequences.filter((x) => x.id !== s.id)
      this.seqId = null
      this.renderSequenceSelect(); this.renderTrack()
    } catch (e) { this.flash(e.message, true) }
  }

  renameSequence() {
    if (!this.seq) return
    this.seq.name = this.seqNameTarget.value.trim() || this.seq.name
    this.renderSequenceSelect()
    this.queueSequenceSave()
  }

  crossfadeChanged() {
    if (!this.seq) return
    this.seq.crossfade_sec = clamp(Number(this.crossfadeTarget.value) || 0, 0, 30)
    this.renderTrackFooter()
    this.queueSequenceSave()
  }

  queueSequenceSave() {
    const s = this.seq
    if (!s) return
    this.pendingSave = s
    this.debounce("seq", 400, () => this.flushSave())
  }

  async flushSave() {
    clearTimeout(this.timers.seq)
    const s = this.pendingSave
    if (!s) return
    this.pendingSave = null
    try {
      const saved = await this.api("PATCH", `/sequences/${s.id}`, { name: s.name, crossfade_sec: s.crossfade_sec, items: s.items })
      s.items = saved.items
    } catch (e) { this.flash(`Sequence not saved: ${e.message}`, true) }
  }

  uid() { return Math.random().toString(16).slice(2, 10) }

  addToSequence(clipId, index = null) {
    if (!this.seq) return this.flash("Create a sequence first.", true)
    const item = { uid: this.uid(), clip_id: clipId, gain_db: 0, fade_in: 0, fade_out: 0 }
    this.seq.items.splice(index ?? this.seq.items.length, 0, item)
    this.renderTrack()
    this.queueSequenceSave()
  }

  async wholeSourceClip(sourceId) {
    const s = this.sourceById(sourceId)
    const c = await this.api("POST", "/clips", { source_id: s.id, in: 0, out: s.duration_sec, name: `${s.name} (full)` })
    this.clips.push(c)
    this.renderClips()
    return c
  }

  renderTrack() {
    const track = this.trackTarget
    track.replaceChildren()
    const items = this.seq?.items || []
    if (!this.seq) track.append(h("span", { class: "seq-empty", text: "Create a sequence to start stitching." }))
    else if (!items.length) track.append(h("span", { class: "seq-empty", text: "Drag clips here (or press + on a clip) to build the stitch order." }))
    items.forEach((item, i) => {
      const c = this.clipById(item.clip_id)
      if (!c) return
      const len = c.duration
      const field = (label, key, step, min, max) => {
        const input = h("input", { type: "number", step, min, max, value: item[key], "aria-label": `${label} for ${c.name}`,
          onfocus: () => { block.draggable = false }, onblur: () => { block.draggable = true },
          onchange: (e) => { item[key] = clamp(Number(e.target.value) || 0, min, max); e.target.value = item[key]; this.queueSequenceSave() } })
        return h("label", {}, label, input)
      }
      const block = h("div", {
        class: "block", draggable: true, "data-uid": item.uid, style: `width:${clamp(len * 8, 150, 520)}px`,
        ondragstart: (e) => { e.dataTransfer.setData("application/x-ae-block", item.uid); e.dataTransfer.effectAllowed = "move"; setTimeout(() => block.classList.add("dragging")) },
        ondragend: () => { block.classList.remove("dragging"); this.clearDropMark() }
      },
      h("div", { class: "top" },
        h("span", { class: "dur", text: String(i + 1) }),
        h("span", { class: "nm", text: c.name, title: c.name }),
        h("button", { class: "icon-btn", type: "button", title: "Move earlier", "aria-label": `Move ${c.name} earlier`, text: "◀", onclick: () => this.moveItem(item.uid, -1) }),
        h("button", { class: "icon-btn", type: "button", title: "Move later", "aria-label": `Move ${c.name} later`, text: "▶", onclick: () => this.moveItem(item.uid, 1) }),
        h("button", { class: "icon-btn danger", type: "button", title: "Remove from sequence", "aria-label": `Remove ${c.name} from sequence`, text: "×", onclick: () => this.removeItem(item.uid) })),
      h("span", { class: "dur", text: dur(len) }),
      h("div", { class: "fields" }, field("gain dB", "gain_db", 0.5, -40, 12), field("fade in", "fade_in", 0.05, 0, 30), field("fade out", "fade_out", 0.05, 0, 30)))
      track.append(block)
    })
    this.renderTrackFooter()
  }

  renderTrackFooter() {
    const items = (this.seq?.items || []).map((i) => this.clipById(i.clip_id)).filter(Boolean)
    const cf = this.seq?.crossfade_sec || 0
    const total = this.sequenceLength(items.map((c) => c.duration), cf)
    this.seqTotalTarget.textContent = items.length ? `${items.length} clip${items.length > 1 ? "s" : ""} · ${dur(total)} total` : ""
  }

  sequenceLength(durs, cf) {
    return durs.reduce((sum, d, i) => (i === 0 ? d : sum + d - Math.min(cf, d / 2, durs[i - 1] / 2)), 0)
  }

  moveItem(uid, delta) {
    const items = this.seq.items, i = items.findIndex((x) => x.uid === uid), j = i + delta
    if (j < 0 || j >= items.length) return
    ;[items[i], items[j]] = [items[j], items[i]]
    this.renderTrack()
    this.queueSequenceSave()
    this.trackTarget.querySelector(`[data-uid="${uid}"] .icon-btn[title^="Move ${delta < 0 ? "earlier" : "later"}"]`)?.focus()
  }

  removeItem(uid) {
    this.seq.items = this.seq.items.filter((x) => x.uid !== uid)
    this.renderTrack()
    this.queueSequenceSave()
  }

  dropIndex(e) {
    const blocks = [...this.trackTarget.querySelectorAll(".block:not(.dragging)")]
    const idx = blocks.findIndex((b) => { const r = b.getBoundingClientRect(); return e.clientX < r.left + r.width / 2 })
    return { blocks, idx: idx === -1 ? blocks.length : idx }
  }

  clearDropMark() {
    this.trackTarget.classList.remove("over")
    this.trackTarget.querySelector(".drop-mark")?.remove()
  }

  trackDragOver(e) {
    const types = [...e.dataTransfer.types]
    if (!types.some((t) => t.startsWith("application/x-ae-"))) return
    e.preventDefault()
    e.dataTransfer.dropEffect = types.includes("application/x-ae-block") ? "move" : "copy"
    this.trackTarget.classList.add("over")
    const { blocks, idx } = this.dropIndex(e)
    let mark = this.trackTarget.querySelector(".drop-mark")
    if (!mark) mark = h("div", { class: "drop-mark" })
    this.trackTarget.insertBefore(mark, blocks[idx] || null)
  }

  trackDragLeave(e) { if (!this.trackTarget.contains(e.relatedTarget)) this.clearDropMark() }

  async trackDrop(e) {
    e.preventDefault()
    const { idx: visualIdx, blocks } = this.dropIndex(e)
    this.clearDropMark()
    if (!this.seq) return this.flash("Create a sequence first.", true)
    const dt = e.dataTransfer
    const items = this.seq.items
    try {
      const blockUid = dt.getData("application/x-ae-block")
      const clipId = dt.getData("application/x-ae-clip")
      const sourceId = dt.getData("application/x-ae-source")
      if (blockUid) {
        const uidsBefore = blocks.slice(0, visualIdx).map((b) => b.dataset.uid)
        const moving = items.find((i) => i.uid === blockUid)
        const rest = items.filter((i) => i.uid !== blockUid)
        const at = rest.filter((i) => uidsBefore.includes(i.uid)).length
        rest.splice(at, 0, moving)
        this.seq.items = rest
        this.renderTrack(); this.queueSequenceSave()
      } else if (clipId) {
        this.addToSequence(clipId, blocks.slice(0, visualIdx).length)
      } else if (sourceId) {
        const c = await this.wholeSourceClip(sourceId)
        this.addToSequence(c.id, blocks.slice(0, visualIdx).length)
      }
    } catch (err) { this.flash(err.message, true) }
  }

  // ------------------------------------------------------- sequence preview

  async previewSequence() {
    if (this.active?.kind === "seq") return this.stopAll()
    const s = this.seq
    const entries = (s?.items || []).map((i) => ({ item: i, clip: this.clipById(i.clip_id) })).filter((x) => x.clip)
    if (!entries.length) return this.flash("Nothing in the sequence to preview.", true)
    this.stopAll()
    try {
      await Promise.all([...new Set(entries.map((x) => x.clip.source_id))].map((id) => this.loadBuffer(id)))
    } catch (e) { return this.flash(`Cannot preview: ${e.message}`, true) }
    const ctx = this.ctx()
    await ctx.resume()
    const cfg = s.crossfade_sec || 0
    const t0 = ctx.currentTime + 0.12
    const run = { kind: "seq", nodes: [], gains: [], raf: 0 }
    this.active = run
    let cursor = 0
    const timeline = []
    entries.forEach(({ item, clip }, k) => {
      const len = clip.duration
      const overlap = k === 0 ? 0 : Math.min(cfg, len / 2, entries[k - 1].clip.duration / 2)
      const start = cursor - overlap
      const next = entries[k + 1]
      const outOverlap = next ? Math.min(cfg, len / 2, next.clip.duration / 2) : 0
      const peak = Math.pow(10, (item.gain_db || 0) / 20)
      const inLen = Math.min(len, Math.max(item.fade_in || 0, overlap))
      const outLen = Math.min(len, Math.max(item.fade_out || 0, outOverlap))
      const g = ctx.createGain()
      const a = t0 + start, b = a + len
      g.gain.setValueAtTime(inLen > 0 ? 0 : peak, a)
      if (inLen > 0) g.gain.linearRampToValueAtTime(peak, a + inLen)
      if (outLen > 0) {
        g.gain.setValueAtTime(peak, Math.max(a + inLen, b - outLen))
        g.gain.linearRampToValueAtTime(0, b)
      }
      const node = ctx.createBufferSource()
      node.buffer = this.buffers.get(clip.source_id)
      node.connect(g).connect(ctx.destination)
      node.start(a, clip.in, len)
      run.nodes.push(node); run.gains.push(g)
      timeline.push({ start, end: start + len })
      cursor = start + len
    })
    run.nodes[run.nodes.length - 1].onended = () => { if (this.active === run) this.stopAll() }
    this.previewBtnTarget.textContent = "Stop"
    const blocks = [...this.trackTarget.querySelectorAll(".block")]
    const tick = () => {
      if (this.active !== run) return
      const el = ctx.currentTime - t0
      blocks.forEach((b, i) => b.classList.toggle("playing", !!timeline[i] && el >= timeline[i].start && el < timeline[i].end))
      run.raf = requestAnimationFrame(tick)
    }
    run.raf = requestAnimationFrame(tick)
  }

  // ---------------------------------------------------------------- renders

  async renderSequence() {
    const s = this.seq
    if (!s) return this.flash("Create a sequence first.", true)
    if (!s.items.length) return this.flash("Add at least one clip to the sequence.", true)
    try {
      await this.flushSave()
      const r = await this.api("POST", "/renders", { sequence_id: s.id, format: this.formatTarget.value })
      this.trackRender(r)
      this.flash(`Rendering "${s.name}" as a new ${this.formatTarget.value} track…`)
    } catch (e) { this.flash(e.message, true) }
  }

  trackRender(r) {
    this.renders = [r, ...this.renders.filter((x) => x.id !== r.id)]
    this.renderRenders()
    this.pollRender(r.id)
  }

  pollRender(id) {
    clearTimeout(this.pollTimers.get(id))
    this.pollTimers.set(id, setTimeout(async () => {
      try {
        const r = await this.api("GET", `/renders/${id}`)
        const was = this.renders.find((x) => x.id === id)
        this.renders = this.renders.map((x) => (x.id === id ? r : x))
        this.renderRenders()
        if (["done", "failed"].includes(r.status)) {
          this.pollTimers.delete(id)
          if (r.status === "done" && was?.status !== "done") await this.refreshState(`Rendered ${r.results.length} new track${r.results.length > 1 ? "s" : ""}: ${r.results.map((x) => x.name).join(", ")}`)
          if (r.status === "failed") this.flash(`Render failed: ${r.error}`, true)
        } else this.pollRender(id)
      } catch (e) { this.flash(e.message, true) }
    }, 1200))
  }

  async refreshState(message) {
    try {
      const s = await this.api("GET", "/state")
      const known = new Set(this.sources.map((x) => x.id))
      this.sources = s.sources
      this.clips = s.clips
      this.freeMb = s.free_mb
      this.renderSources(); this.renderClips(); this.renderTrack(); this.renderDisk()
      if (message) this.flash(message)
      return this.sources.filter((x) => !known.has(x.id))
    } catch (e) { this.flash(e.message, true) }
  }

  renderRenders() {
    const ul = this.rendersTarget
    ul.replaceChildren(...this.renders.slice(0, 6).map((r) => h("li", { class: `job ${r.status}` },
      h("span", { class: "st", text: r.status }),
      h("span", { text: r.name }),
      h("span", { class: "meta", text: r.status === "failed" ? r.error : `${r.progress}/${r.total}` }),
      ...(r.status === "done" ? r.results.flatMap((x) => this.renderResultControls(r, x)) : []))))
  }

  renderResultControls(r, result) {
    const send = h("select", { class: "f-input", "aria-label": `Send ${result.name} to…` },
      h("option", { value: "", text: "Send to…" }),
      h("option", { value: "break", text: "radio breaks (new draft)" }),
      ...this.lanes.map((l) => h("option", { value: `lane:${l.id}`, text: `playlist · ${l.name}` })))
    return [
      h("button", { class: "btn small", type: "button", text: `Open ${result.name}`, onclick: () => this.sourceById(result.source_id) && this.selectSource(result.source_id) }),
      h("a", { class: "btn small", href: `${BASE}/sources/${result.source_id}/audio?download=1`, text: "Download" }),
      h("button", { class: "btn small", type: "button", text: "Send", onclick: () => this.sendTo(result.source_id, send.value) }),
      send
    ]
  }

  async sendTo(sourceId, target) {
    if (!target) return this.flash("Pick a destination in the “Send to…” list first.", true)
    const body = target === "break" ? { to: "radio_break" } : { to: "playlist", lane_id: target.slice(5) }
    try {
      const r = await this.api("POST", `/sources/${sourceId}/send_to`, body)
      this.flash(r.message || "Sent.")
    } catch (e) { this.flash(e.message, true) }
  }

  async refreshDisk() { await this.refreshState() }

  renderDisk() {
    const n = this.diskNoteTarget
    if (this.freeMb == null) return
    n.textContent = `${this.freeMb} MB free · renders always write new files`
    n.style.color = this.freeMb < 1024 ? "var(--rose-light)" : ""
  }

  // --------------------------------------------------------------- keyboard

  keydown(e) {
    if (e.defaultPrevented || e.metaKey || e.ctrlKey) return
    const tag = e.target.tagName
    if (["INPUT", "TEXTAREA", "SELECT"].includes(tag) || e.target.isContentEditable) return
    if (e.target.tagName === "BUTTON" && (e.key === " " || e.key === "Enter")) return
    const k = e.key
    if (k === " ") { e.preventDefault(); this.togglePlay() }
    else if (k === "m" || k === "M") { e.preventDefault(); this.addMarker() }
    else if (k === "c" || k === "C") this.clipSelection()
    else if (k === "s" || k === "S") this.playSelection()
    else if (k === "Delete" || k === "Backspace") { if (this.selMarker) { e.preventDefault(); this.deleteMarker() } }
    else if (k === "=" || k === "+") this.zoomIn()
    else if (k === "-") this.zoomOut()
    else if (k === "0") this.zoomFit()
    else if (k === "Escape") { this.sel = null; this.selMarker = null; this.renderMarkers(); this.draw() }
    else if (k === "ArrowLeft" || k === "ArrowRight") {
      const step = e.altKey ? 0.0001 : e.shiftKey ? 0.001 : 0.01
      const dir = k === "ArrowLeft" ? -1 : 1
      if (this.nudge(dir * step)) e.preventDefault()
    }
  }
}
