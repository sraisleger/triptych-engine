import { Controller } from "@hotwired/stimulus"

let HlsPromise = null

async function loadHls() {
  if (HlsPromise) return HlsPromise
  HlsPromise = import("hls.js").then((mod) => {
    const Hls = mod.default || mod
    console.log("[Triptych:album] hls.js loaded:", typeof Hls, !!Hls.Events)
    return Hls
  }).catch((err) => {
    console.error("[Triptych:album] hls.js import failed:", err)
    return null
  })
  return HlsPromise
}

// Album player, Phase 3: dual-element GainNode crossfade for variant
// switching (port of the React app's audioEngine, adapted per spec §5.5 —
// 2 elements instead of 3 lock-stepped; 0.45s "atmospheric" fade preset),
// plus the Phase 2 basic transport. Keys: 1/2/3 switch variants, ←/→ step
// tracks, Space play/pause. No-Web-Audio fallback: position-preserving hard
// reload. loadHls + HLS config copied from transport_controller.js — the
// original file is untouched.
const CROSSFADE_SECONDS = 0.45

export default class extends Controller {
  static targets = ["currentTime", "progress", "tlProgress", "nowTitle", "plate", "variantNote"]
  static values = { playlistUrl: String, sessionId: String, albumId: String, trackMap: String }

  connect() {
    this.audio = null
    this.hls = null
    this.Hls = null
    this.playing = false
    this.duration = 0
    this._manifestParsed = false
    this._pendingPlay = false
    this._switching = false
    this._audioCtx = null
    this._trackMap = this.parseTrackMap()

    this._onKeydown = (event) => this.handleKeydown(event)
    document.addEventListener("keydown", this._onKeydown)
  }

  disconnect() {
    document.removeEventListener("keydown", this._onKeydown)
    this.stopPlayback()
  }

  parseTrackMap() {
    try {
      const map = JSON.parse(this.trackMapValue)
      return Array.isArray(map) ? map : []
    } catch (err) {
      console.error("[Triptych:album] bad track map:", err)
      return []
    }
  }

  handleKeydown(event) {
    if (event.target instanceof HTMLInputElement || event.target instanceof HTMLTextAreaElement) return
    switch (event.code) {
      case "Space":
        event.preventDefault()
        this.toggle()
        break
      case "ArrowLeft":
        event.preventDefault()
        this.prevTrack()
        break
      case "ArrowRight":
        event.preventDefault()
        this.nextTrack()
        break
      case "Digit1": case "Numpad1": this.switchVariantByKey("A"); break
      case "Digit2": case "Numpad2": this.switchVariantByKey("B"); break
      case "Digit3": case "Numpad3": this.switchVariantByKey("C"); break
    }
  }

  toggle() {
    this.playing ? this.pause() : this.play()
  }

  async play() {
    if (!this.audio) await this.setupAudio()
    if (!this.audio) return console.error("[Triptych:album] play aborted: no audio element")

    if (this.hls && this.Hls) {
      if (this._manifestParsed) return this._doPlay()

      this._pendingPlay = true
      this.hls.once(this.Hls.Events.MANIFEST_PARSED, () => {
        clearTimeout(this._playTimeout)
        if (this._pendingPlay) {
          this._pendingPlay = false
          this._doPlay()
        }
      })
      this.hls.startLoad(0)
      this._playTimeout = setTimeout(() => {
        if (this._pendingPlay) {
          console.warn("[Triptych:album] manifest parse timeout, attempting play anyway")
          this._pendingPlay = false
          this._doPlay()
        }
      }, 10000)
    } else if (this.audio.src) {
      this._doPlay()
    }
  }

  _doPlay() {
    if (!this.audio) return
    this.audio.play().then(() => {
      this.playing = true
      const btn = this.element.querySelector(".btn-play")
      btn.classList.add("playing")
      btn.textContent = "⏸"
      this.startProgressTracking()
    }).catch((err) => console.error("[Triptych:album] playback failed:", err.name, err.message))
  }

  pause() {
    if (this.audio) this.audio.pause()
    this.playing = false
    const btn = this.element.querySelector(".btn-play")
    btn.classList.remove("playing")
    btn.textContent = "▶"
    this.stopProgressTracking()
  }

  async setupAudio() {
    this.audio = new Audio()
    this.audio.crossOrigin = "anonymous"

    const playlistUrl = this.playlistUrlValue
    console.log("[Triptych:album] setupAudio, playlist:", playlistUrl)

    if (this.audio.canPlayType("application/vnd.apple.mpegurl") === "probably") {
      this.audio.src = playlistUrl
    } else {
      this.Hls = await loadHls()
      if (!this.Hls) return console.error("[Triptych:album] hls.js unavailable, cannot play")

      this.hls = new this.Hls({
        enableWorker: true,
        lowLatencyMode: false,
        autoStartLoad: false,
        startPosition: 0,
        backBufferLength: 30,
        maxBufferLength: 30,
        maxMaxBufferLength: 60,
        startFragPrefetch: true,
        manifestLoadingTimeOut: 10000,
        manifestLoadingMaxTimeOut: 20000,
        levelLoadingTimeOut: 10000,
        fragLoadingTimeOut: 20000
      })
      this.hls.loadSource(playlistUrl)
      this.hls.attachMedia(this.audio)

      this.hls.on(this.Hls.Events.MANIFEST_PARSED, () => {
        this._manifestParsed = true
        this.duration = this.audio.duration
      })

      this.hls.on(this.Hls.Events.ERROR, (_event, data) => {
        console.warn("[Triptych:album] hls.js error:", data.type, data.details)
        if (data.fatal) {
          switch (data.type) {
            case this.Hls.ErrorTypes.NETWORK_ERROR:
              this.hls.startLoad()
              break
            case this.Hls.ErrorTypes.MEDIA_ERROR:
              this.hls.recoverMediaError()
              break
            default:
              console.error("[Triptych:album] fatal hls.js error, stopping")
              this.stopPlayback()
              break
          }
        }
      })
    }

    this.audio.addEventListener("loadedmetadata", () => {
      this.duration = this.audio.duration
    })

    this.audio.addEventListener("ended", () => this.pause())
  }

  startProgressTracking() {
    this.progressInterval = setInterval(() => this.updateProgress(), 250)
  }

  stopProgressTracking() {
    if (this.progressInterval) {
      clearInterval(this.progressInterval)
      this.progressInterval = null
    }
  }

  updateProgress() {
    if (!this.audio) return
    const current = this.audio.currentTime
    const total = this.duration || this.audio.duration || this.mapTotal() || 1
    const pct = Math.min(100, (current / total) * 100)

    if (this.hasProgressTarget) this.progressTarget.style.width = `${pct}%`
    if (this.hasTlProgressTarget) this.tlProgressTarget.style.width = `${pct}%`
    if (this.hasCurrentTimeTarget) this.currentTimeTarget.textContent = this.formatTime(current)

    this.highlightCurrentTrack(current)
  }

  highlightCurrentTrack(current) {
    const track = this.trackAt(current)
    if (!track) return
    if (this._currentTrackPosition === track.position) return
    this._currentTrackPosition = track.position

    this.element.querySelectorAll(".tl-segment").forEach((el) => {
      el.classList.toggle("active", Number(el.dataset.trackPosition) === track.position)
    })

    if (this.hasNowTitleTarget) {
      this.nowTitleTarget.textContent = track.work_title || "—"
    }
  }

  trackAt(current) {
    return this._trackMap.find((t) => current >= t.start && current < t.start + Math.max(t.duration, 0.001)) ||
      this._trackMap.filter((t) => t.duration > 0)[this._trackMap.filter((t) => t.duration > 0).length - 1]
  }

  mapTotal() {
    return this._trackMap.reduce((sum, t) => sum + (t.duration || 0), 0)
  }

  playableTracks() {
    return this._trackMap.filter((t) => t.duration > 0)
  }

  seekTo(event) {
    const startTime = parseFloat(event.currentTarget.dataset.startTime)
    if (this.audio && startTime >= 0) this.audio.currentTime = startTime
  }

  prevTrack() {
    if (!this.audio) return
    const current = this.audio.currentTime
    const tracks = this.playableTracks()
    const idx = tracks.findIndex((t) => current >= t.start && current < t.start + t.duration)
    const target = idx === -1 ? tracks[0] : tracks[Math.max(0, idx - 1)]
    // Restart current track if we're >3s into it
    const restart = idx > 0 && current - tracks[idx].start > 3
    if (target) this.audio.currentTime = restart ? tracks[idx].start : target.start
  }

  nextTrack() {
    if (!this.audio) return
    const current = this.audio.currentTime
    const tracks = this.playableTracks()
    const idx = tracks.findIndex((t) => current >= t.start && current < t.start + t.duration)
    const target = idx === -1 ? tracks[0] : tracks[idx + 1]
    if (target) this.audio.currentTime = target.start
  }

  seekBack() {
    if (this.audio) this.audio.currentTime = Math.max(0, this.audio.currentTime - 10)
  }

  seekFwd() {
    if (this.audio) this.audio.currentTime = Math.min(this.duration, this.audio.currentTime + 10)
  }

  stopPlayback() {
    this.stopProgressTracking()
    clearTimeout(this._playTimeout)
    this._pendingPlay = false
    if (this.hls) {
      this.hls.destroy()
      this.hls = null
    }
    if (this.audio) {
      this.audio.pause()
      this.audio = null
    }
    this.playing = false
  }

  // ── Variant switching (Phase 3, spec §5.5) ──

  switchVariant(event) {
    this.switchVariantByKey(event.currentTarget.dataset.variantKey)
  }

  currentTrackPosition() {
    if (!this.audio) return (this._trackMap[0] && this._trackMap[0].position) || 1
    const track = this.trackAt(this.audio.currentTime)
    return (track && track.position) || (this._trackMap[0] && this._trackMap[0].position) || 1
  }

  offsetInTrack() {
    if (!this.audio) return 0
    const track = this.trackAt(this.audio.currentTime)
    return track ? this.audio.currentTime - track.start : 0
  }

  resumeSeconds(resume) {
    const entry = this._trackMap.find((t) => t.position === resume.track_position)
    return entry ? entry.start + resume.offset : 0
  }

  updatePlates(activeKey) {
    this.plateTargets.forEach((plate) => {
      plate.classList.toggle("active", plate.dataset.variantKey === activeKey)
    })
  }

  renderVariantNote(data) {
    if (!this.hasVariantNoteTarget) return
    if (data.pending) {
      this.variantNoteTarget.textContent = `preparing variant ${data.variant_key} — segments rendering…`
      this.variantNoteTarget.classList.add("pending")
    } else {
      this.variantNoteTarget.textContent = `variant ${data.variant_key} · ${data.variant_name}`
      this.variantNoteTarget.classList.remove("pending")
    }
  }

  async switchVariantByKey(key) {
    if (!key || this._switching) return
    const plate = this.plateTargets.find((p) => p.dataset.variantKey === key)
    if (plate && plate.classList.contains("active")) return
    this._switching = true
    if (plate) plate.classList.add("loading")

    try {
      const resp = await fetch(`/trip/albums/${this.albumIdValue}/switch_variant`, {
        method: "PATCH",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": (document.querySelector('meta[name="csrf-token"]') || {}).content || ""
        },
        body: JSON.stringify({
          variant_key: key,
          track_position: this.currentTrackPosition(),
          offset: this.offsetInTrack()
        })
      })
      const data = await resp.json()
      if (!resp.ok || data.error) throw new Error(data.error || `HTTP ${resp.status}`)

      this.playlistUrlValue = data.stream_url
      this._trackMap = Array.isArray(data.track_map) ? data.track_map : this._trackMap
      this.updatePlates(data.variant_key)
      this.renderVariantNote(data)

      const position = this.resumeSeconds(data.resume)
      const wasPlaying = this.playing

      if (wasPlaying && this.canCrossfade()) {
        try {
          await this.crossfadeTo(data.stream_url, position)
        } catch (fadeErr) {
          console.warn("[Triptych:album] crossfade failed, falling back to hard reload:", fadeErr)
          await this.hardReload(position, wasPlaying)
        }
      } else {
        await this.hardReload(position, wasPlaying)
      }
    } catch (err) {
      console.error("[Triptych:album] switch failed:", err)
      if (plate) plate.classList.add("error")
      setTimeout(() => { if (plate) plate.classList.remove("error") }, 2000)
    } finally {
      this._switching = false
      if (plate) plate.classList.remove("loading")
    }
  }

  // Web Audio graph: build/resume the shared AudioContext inside the user
  // gesture (autoplay policy). False when crossfade is unavailable.
  canCrossfade() {
    const Ctx = window.AudioContext || window.webkitAudioContext
    if (!Ctx) return false
    if (!this._audioCtx) {
      try {
        this._audioCtx = new Ctx()
      } catch (err) {
        console.warn("[Triptych:album] no AudioContext:", err)
        return false
      }
    }
    if (this._audioCtx.state === "suspended") this._audioCtx.resume().catch(() => {})
    return true
  }

  // Route an element through its own GainNode exactly once per element.
  gainFor(el) {
    if (!el._triptychGain) {
      const src = this._audioCtx.createMediaElementSource(el)
      const gain = this._audioCtx.createGain()
      gain.gain.value = 1
      src.connect(gain)
      gain.connect(this._audioCtx.destination)
      el._triptychGain = gain
      el._triptychGainSrc = src
    }
    return el._triptychGain
  }

  // Second element loaded at `position`; resolves once the fragment at the
  // seek point is buffered (canplay), with a 5s safety resolve so a slow
  // pump degrades to a late fade instead of a stall.
  buildElement(url, position) {
    return new Promise((resolve, reject) => {
      const el = new Audio()
      el.crossOrigin = "anonymous"
      const bust = url.includes("?") ? `${url}&t=${Date.now()}` : `${url}?t=${Date.now()}`
      let hls = null
      const timeout = setTimeout(() => resolve({ el, hls }), 5000)

      el.addEventListener("canplay", () => { clearTimeout(timeout); resolve({ el, hls }) }, { once: true })

      if (el.canPlayType("application/vnd.apple.mpegurl") === "probably") {
        el.src = bust
        el.addEventListener("loadedmetadata", () => {
          try { el.currentTime = position } catch (err) { console.warn("[Triptych:album] native seek:", err) }
        }, { once: true })
      } else {
        loadHls().then((Hls) => {
          if (!Hls) { clearTimeout(timeout); reject(new Error("hls.js unavailable")); return }
          hls = new Hls({
            enableWorker: true, lowLatencyMode: false, autoStartLoad: false,
            startPosition: 0, backBufferLength: 30, maxBufferLength: 30,
            maxMaxBufferLength: 60, startFragPrefetch: true,
            manifestLoadingTimeOut: 10000, manifestLoadingMaxTimeOut: 20000,
            levelLoadingTimeOut: 10000, fragLoadingTimeOut: 20000
          })
          hls.loadSource(bust)
          hls.attachMedia(el)
          hls.on(Hls.Events.MANIFEST_PARSED, () => { hls.startLoad(position) })
          el.addEventListener("loadedmetadata", () => {
            try { el.currentTime = position } catch (err) { console.warn("[Triptych:album] seek:", err) }
          }, { once: true })
          hls.on(Hls.Events.ERROR, (_event, data) => {
            if (data.fatal) { clearTimeout(timeout); reject(new Error(`hls.js fatal: ${data.details}`)) }
          })
        })
      }
    })
  }

  // Dual-element gain crossfade at the current cut point (spec §5.5): the
  // incoming element starts near-silent, both gains ramp over the fade
  // preset, then the old element + HLS instance are torn down.
  async crossfadeTo(url, position) {
    const { el: incomingEl, hls: incomingHls } = await this.buildElement(url, position)
    if (!this._audioCtx) throw new Error("no AudioContext")

    const activeGain = this.audio ? this.gainFor(this.audio) : null
    const incomingGain = this.gainFor(incomingEl)
    incomingGain.gain.value = 0.0001

    await incomingEl.play()

    const now = this._audioCtx.currentTime
    incomingGain.gain.setValueAtTime(incomingGain.gain.value, now)
    incomingGain.gain.linearRampToValueAtTime(1, now + CROSSFADE_SECONDS)
    if (activeGain) {
      activeGain.gain.setValueAtTime(activeGain.gain.value, now)
      activeGain.gain.linearRampToValueAtTime(0.0001, now + CROSSFADE_SECONDS)
    }

    const oldAudio = this.audio
    const oldHls = this.hls
    this.audio = incomingEl
    this.hls = incomingHls
    this._manifestParsed = true
    this._currentTrackPosition = null
    this.updateProgress()

    setTimeout(() => {
      if (oldHls) oldHls.destroy()
      if (oldAudio) {
        oldAudio.pause()
        if (oldAudio._triptychGainSrc) oldAudio._triptychGainSrc.disconnect()
        oldAudio.removeAttribute("src")
        oldAudio.load()
      }
    }, CROSSFADE_SECONDS * 1000 + 100)
  }

  // No-Web-Audio fallback (spec §5.5 step 5): position-preserving hard
  // reload of the playlist — not fade-smooth, but honest.
  async hardReload(position, wasPlaying) {
    this.stopPlayback()
    await this.setupAudio()
    if (!this.audio) return
    if (position > 0) {
      if (this.hls && this.Hls) {
        await new Promise((resolve) => {
          const timeout = setTimeout(resolve, 5000)
          this.hls.once(this.Hls.Events.MANIFEST_PARSED, () => {
            clearTimeout(timeout)
            this._manifestParsed = true
            try { this.audio.currentTime = position } catch (err) { console.warn("[Triptych:album] reload seek:", err) }
            resolve()
          })
          this.hls.startLoad(position)
        })
      } else {
        await new Promise((resolve) => {
          const timeout = setTimeout(resolve, 5000)
          this.audio.addEventListener("loadedmetadata", () => {
            clearTimeout(timeout)
            try { this.audio.currentTime = position } catch (err) { console.warn("[Triptych:album] reload seek:", err) }
            resolve()
          }, { once: true })
        })
      }
    }
    if (wasPlaying) this._doPlay()
  }

  formatTime(seconds) {
    const m = Math.floor(seconds / 60)
    const s = Math.floor(seconds % 60)
    return `${m}:${s.toString().padStart(2, "0")}`
  }
}
