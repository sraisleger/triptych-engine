import { Controller } from "@hotwired/stimulus"

let HlsPromise = null

async function loadHls() {
  if (HlsPromise) return HlsPromise
  HlsPromise = import("hls.js").then((mod) => {
    const Hls = mod.default || mod
    console.log("[Triptych] hls.js loaded:", typeof Hls, !!Hls.Events)
    return Hls
  }).catch((err) => {
    console.error("[Triptych] hls.js import failed:", err)
    return null
  })
  return HlsPromise
}

export default class extends Controller {
  static targets = ["currentTime", "progress", "section"]
  static values = { playlistUrl: String, sessionId: String }

  connect() {
    this.audio = null
    this.hls = null
    this.Hls = null
    this.playing = false
    this.duration = 0
    this._pendingPlay = false
    this._manifestParsed = false

    // The playlist carries #EXT-X-ENDLIST once a take is fully segmented, so
    // hls.js stops polling for updates. A committed splice rewrites the
    // playlist server-side, so reload it explicitly when that happens.
    this._onSpliceCommitted = () => this.reloadPlaylist()
    document.addEventListener("triptych--slot:committed", this._onSpliceCommitted)

    // Style studio: reload playlist when style switches
    this._onStyleSwitch = (event) => this.reloadPlaylist(event.detail?.position)
    this.element.addEventListener("triptych--style-studio:reloadPlaylist", this._onStyleSwitch)
  }

  dispatchAudioReady() {
    this.element.dispatchEvent(new CustomEvent("triptych:audio:ready", { detail: { audio: this.audio } }))
  }

  disconnect() {
    document.removeEventListener("triptych--slot:committed", this._onSpliceCommitted)
    this.element.removeEventListener("triptych--style-studio:reloadPlaylist", this._onStyleSwitch)
    this.stopPlayback()
  }

  // Re-fetch the playlist and resume from the current playhead.
  // For style switches, the underlying segments change completely, so we
  // must fully destroy and recreate the HLS instance to avoid fragParsingError.
  // resumePosition: optional seconds offset to seek to after reload (for style switches).
  reloadPlaylist(resumePosition) {
    if (!this.hls && !this.audio) return

    const wasPlaying = this.playing
    const position = (typeof resumePosition === "number" && resumePosition > 0)
      ? resumePosition
      : (this.audio ? this.audio.currentTime : 0)

    console.log("[Triptych] reloading playlist (full recreate) at", position.toFixed(2))

    // Stop progress tracking and pending state
    this.stopProgressTracking()
    clearTimeout(this._playTimeout)
    this._pendingPlay = false
    this.playing = false

    // Update play button
    const btn = this.element.querySelector(".btn-play")
    if (btn) {
      btn.classList.remove("playing")
      btn.textContent = "▶"
    }

    // Destroy old HLS instance to clear all internal state
    if (this.hls) {
      this.hls.destroy()
      this.hls = null
    }

    // Reset audio element but keep it for reuse
    if (this.audio) {
      this.audio.pause()
      this.audio.removeAttribute("src")
      this.audio.load()
    } else {
      // Need to create audio element
      this.audio = new Audio()
      this.audio.id = "triptych-audio"
      this.audio.crossOrigin = "anonymous"
      this.element._triptychAudio = this.audio
      this.dispatchAudioReady()
    }

    // Recreate with cache-busting URL to force fresh manifest fetch
    const cacheBustUrl = this.playlistUrlValue + "?t=" + Date.now()
    this._manifestParsed = false

    if (this.audio.canPlayType("application/vnd.apple.mpegurl") === "probably") {
      console.log("[Triptych] native HLS reload")
      this.audio.src = cacheBustUrl
      this.audio.addEventListener("loadedmetadata", () => {
        this._manifestParsed = true
        if (wasPlaying) this._doPlay()
      }, { once: true })
    } else if (this.Hls) {
      console.log("[Triptych] hls.js reload")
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
      this.hls.loadSource(cacheBustUrl)
      this.hls.attachMedia(this.audio)

      this.hls.on(this.Hls.Events.MANIFEST_PARSED, () => {
        this._manifestParsed = true
        this.duration = this.audio.duration
        if (position > 0) {
          this.audio.currentTime = position
        }
        if (wasPlaying) this._doPlay()
      })

      this.hls.on(this.Hls.Events.ERROR, (_event, data) => {
        console.warn("[Triptych] hls.js error:", data.type, data.details)
        if (data.fatal) {
          switch (data.type) {
            case this.Hls.ErrorTypes.NETWORK_ERROR:
              this.hls.startLoad()
              break
            case this.Hls.ErrorTypes.MEDIA_ERROR:
              this.hls.recoverMediaError()
              break
            default:
              console.error("[Triptych] fatal hls.js error, stopping")
              this.stopPlayback()
              break
          }
        }
      })

      this.hls.startLoad(position)
    }
  }

  toggle() {
    if (this.playing) {
      this.pause()
    } else {
      this.play()
    }
  }

  async play() {
    if (!this.audio) {
      await this.setupAudio()
    }

    if (!this.audio) {
      console.error("[Triptych] play aborted: no audio element")
      return
    }

    if (this.hls && this.Hls) {
      // Manifest already parsed (resuming after pause) — just resume.
      if (this._manifestParsed) {
        this._doPlay()
        return
      }

      this._pendingPlay = true

      // Attach listener BEFORE startLoad to avoid missing the event
      this.hls.once(this.Hls.Events.MANIFEST_PARSED, () => {
        console.log("[Triptych] manifest parsed, playing")
        clearTimeout(this._playTimeout)
        if (this._pendingPlay) {
          this._pendingPlay = false
          this._doPlay()
        }
      })

      // autoStartLoad is false, so this is what actually begins fragment
      // loading — explicitly from position 0.
      this.hls.startLoad(0)

      // Safety timeout — if manifest doesn't parse in 10s, try anyway
      this._playTimeout = setTimeout(() => {
        if (this._pendingPlay) {
          console.warn("[Triptych] manifest parse timeout, attempting play anyway")
          this._pendingPlay = false
          this._doPlay()
        }
      }, 10000)
    } else if (this.audio.src) {
      this._doPlay()
    } else {
      console.error("[Triptych] play aborted: no source and no hls")
    }
  }

  _doPlay() {
    if (!this.audio) return
    this.audio.play().then(() => {
      this.playing = true
      this.element.querySelector(".btn-play").classList.add("playing")
      this.element.querySelector(".btn-play").textContent = "⏸"
      this.startProgressTracking()
      this.element.dispatchEvent(new CustomEvent("triptych:audio:play"))
    }).catch((err) => {
      console.error("[Triptych] playback failed:", err.name, err.message)
    })
  }

  pause() {
    if (this.audio) {
      this.audio.pause()
    }
    this.playing = false
    this.element.querySelector(".btn-play").classList.remove("playing")
    this.element.querySelector(".btn-play").textContent = "▶"
    this.stopProgressTracking()
    this.element.dispatchEvent(new CustomEvent("triptych:audio:pause"))
  }

  async setupAudio() {
    this.audio = new Audio()
    this.audio.id = "triptych-audio"
    this.audio.crossOrigin = "anonymous"
    this.element._triptychAudio = this.audio
    this.dispatchAudioReady()

    const playlistUrl = this.playlistUrlValue
    console.log("[Triptych] setupAudio, playlist:", playlistUrl)

    if (this.audio.canPlayType("application/vnd.apple.mpegurl") === "probably") {
      console.log("[Triptych] using native HLS")
      this.audio.src = playlistUrl
    } else {
      console.log("[Triptych] loading hls.js...")
      this.Hls = await loadHls()
      if (!this.Hls) {
        console.error("[Triptych] hls.js unavailable, cannot play")
        return
      }

      console.log("[Triptych] creating hls.js instance")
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
        console.warn("[Triptych] hls.js error:", data.type, data.details)
        if (data.fatal) {
          switch (data.type) {
            case this.Hls.ErrorTypes.NETWORK_ERROR:
              this.hls.startLoad()
              break
            case this.Hls.ErrorTypes.MEDIA_ERROR:
              this.hls.recoverMediaError()
              break
            default:
              console.error("[Triptych] fatal hls.js error, stopping")
              this.stopPlayback()
              break
          }
        }
      })
    }

    this.audio.addEventListener("loadedmetadata", () => {
      this.duration = this.audio.duration
    })

    this.audio.addEventListener("ended", () => {
      this.pause()
    })
  }

  startProgressTracking() {
    this.progressInterval = setInterval(() => {
      this.updateProgress()
    }, 250)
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
    const duration = this.duration || this.audio.duration || 1
    const pct = (current / duration) * 100

    if (this.hasProgressTarget) {
      this.progressTarget.style.width = `${pct}%`
    }

    if (this.hasCurrentTimeTarget) {
      this.currentTimeTarget.textContent = this.formatTime(current)
    }
  }

  seekTo(event) {
    const startTime = parseFloat(event.currentTarget.dataset.startTime)
    if (this.audio && startTime) {
      this.audio.currentTime = startTime
      this.updateProgress()
    }
  }

  seekBack() {
    if (this.audio) {
      this.audio.currentTime = Math.max(0, this.audio.currentTime - 10)
      this.updateProgress()
    }
  }

  seekFwd() {
    if (this.audio) {
      this.audio.currentTime = Math.min(this.duration, this.audio.currentTime + 10)
      this.updateProgress()
    }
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

  async commitSeam(event) {
    const seamId = event.currentTarget.dataset.seamId
    const quantize = event.currentTarget.dataset.quantize || "section"
    const sessionId = this.sessionIdValue

    if (!seamId || !sessionId) return

    const btn = event.currentTarget
    btn.disabled = true
    btn.textContent = "…"

    try {
      const resp = await fetch(`/trip/sessions/${sessionId}/splice`, {
        method: "POST",
        headers: { "Content-Type": "application/json", "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')?.content || "" },
        body: JSON.stringify({ seam_id: seamId, quantize: quantize })
      })

      const data = await resp.json()

      if (data.error) {
        console.error("Splice failed:", data.error)
        btn.textContent = "✗"
        setTimeout(() => { btn.textContent = "⇄"; btn.disabled = false }, 2000)
      } else {
        btn.textContent = "✓"
        btn.style.color = "var(--amber)"
        console.log("Splice armed:", data)
        this.refreshPanels(data)
        setTimeout(() => { btn.textContent = "⇄"; btn.disabled = false; btn.style.color = "" }, 3000)
      }
    } catch (err) {
      console.error("Splice request failed:", err)
      btn.textContent = "✗"
      setTimeout(() => { btn.textContent = "⇄"; btn.disabled = false }, 2000)
    }
  }

  refreshPanels(data) {
    if (data.deal_html) {
      const deal = document.getElementById("triptych-deal")
      if (deal) deal.outerHTML = data.deal_html
    }
    if (data.past_html) {
      const past = document.getElementById("triptych-past")
      if (past) past.outerHTML = data.past_html
    }
    if (data.ribbon_html) {
      const ribbon = document.getElementById("triptych-cut-ribbon")
      if (ribbon) {
        ribbon.outerHTML = data.ribbon_html
        const newRibbon = document.getElementById("triptych-cut-ribbon")
        if (newRibbon) newRibbon.dispatchEvent(new CustomEvent("triptych:ribbon:updated"))
      }
    }
  }

  formatTime(seconds) {
    const m = Math.floor(seconds / 60)
    const s = Math.floor(seconds % 60)
    return `${m}:${s.toString().padStart(2, "0")}`
  }
}
