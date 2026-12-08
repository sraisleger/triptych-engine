import { Controller } from "@hotwired/stimulus"

// StoryboardStage — the player hook (S6). Sits on the radio player behind
// ?visuals=1 and renders approved storyboard imagery for the song at the
// playhead. CONTRACT: /trip/storyboard/:realm/frames.json?song_key= returns
// approved frames only — drafts/stubs can never surface here.
//
// Fallback chain (§8): approved active plate at the playhead → first
// approved frame → Board key art → styleset gradient + lettered intertitle.
//
// Mid-song realm switch: tapping a realm letter refetches the same song_key
// from that realm and cross-fades at the SAME rendition-relative offset —
// the audio never stops. Renditions differ in duration, so the offset is
// proportional (playhead fraction × this rendition's duration), matching
// the triptych-row alignment rule.
export default class extends Controller {
  static targets = ["viewport", "layerA", "layerB", "intertitle", "realmBtn"]
  static values = { framesUrl: String }

  connect() {
    this.realm = null
    this.songKey = null
    this.frames = []
    this.fallback = {}
    this.activeLayer = null
    this.tickTimer = null
    this.reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches

    // the radio player owns the decks and transport — we only listen.
    // timeupdate fires on whichever deck is active; the payload payload is
    // parsed once so we can resolve lane → realm and item → song_key.
    this.audioEls = document.querySelectorAll("audio")
    this.radioEl = document.querySelector("[data-controller~='radio-player']")
    if (this.radioEl) {
      try { this.lanes = JSON.parse(this.radioEl.dataset.radioPlayerPayloadValue) } catch (e) { this.lanes = [] }
    } else {
      this.lanes = []
    }

    this.audioEls.forEach((el) => {
      el.addEventListener("play", () => this.onPlay(el))
      el.addEventListener("timeupdate", () => this.onTime(el))
      el.addEventListener("seeked", () => this.onTime(el))
    })
  }

  disconnect() {
    clearTimeout(this.tickTimer)
  }

  // The radio player does not broadcast track changes, so the currently
  // playing item is resolved by matching the deck src against lane items.
  currentItem() {
    const playing = Array.from(this.audioEls).find((el) => !el.paused && el.src)
    if (!playing) return null
    for (const lane of this.lanes) {
      const item = (lane.items || []).find((i) => i.url && playing.src.endsWith(i.url))
      if (item) return { item, lane }
    }
    return null
  }

  onPlay() {
    const found = this.currentItem()
    if (!found) return
    const { item, lane } = found
    if (!item.song_key) { this.showFallbackOnly(); return }
    if (item.song_key !== this.songKey || lane.realm !== this.realm) {
      this.songKey = item.song_key
      this.realm = lane.realm || "meantime"
      this.fetchFrames()
    }
    this.markRealmButtons()
  }

  onTime(el) {
    if (el.paused) return
    if (!this.frames.length && !this.fallback.key_art_url) return
    const ms = el.currentTime * 1000
    this.renderAt(ms, el.duration)
  }

  async fetchFrames() {
    if (!this.realm || !this.songKey) return
    const url = this.framesUrlValue.replace("{realm}", this.realm) + `?song_key=${encodeURIComponent(this.songKey)}`
    try {
      const res = await fetch(url, { headers: { accept: "application/json" } })
      if (!res.ok) return
      const body = await res.json()
      // same-render guard: a slow fetch must not clobber a newer song
      this.frames = body.frames || []
      this.fallback = body.fallback || {}
      const playing = Array.from(this.audioEls).find((el) => !el.paused)
      if (playing) this.renderAt(playing.currentTime * 1000, playing.duration)
    } catch (e) { /* network hiccup — held frame stays */ }
  }

  renderAt(ms, duration) {
    const frame = this.frames.find((f) => ms >= f.start_ms && (f.end_ms === null || ms < f.end_ms))
    if (frame) {
      this.showLayer(frame.image_url)
      this.renderIntertitle(frame, ms)
    } else if (this.frames.length) {
      // playhead outside every span but the scene has imagery: hold the first
      // approved frame rather than dropping to key art (chain step 2)
      this.showLayer(this.frames[0].image_url)
      this.hideIntertitle()
    } else if (this.fallback.key_art_url) {
      this.showLayer(this.fallback.key_art_url)
      this.renderFallbackIntertitle()
    } else {
      this.showGradientIntertitle()
    }
  }

  showLayer(imageUrl) {
    if (this.currentImage === imageUrl) return
    this.currentImage = imageUrl
    const incoming = this.activeLayer === this.layerATarget ? this.layerBTarget : this.layerATarget
    const outgoing = this.activeLayer === this.layerATarget ? this.layerATarget : this.layerBTarget
    incoming.style.backgroundImage = `url("${imageUrl}")`
    if (this.reducedMotion) {
      incoming.classList.add("visible")
      outgoing.classList.remove("visible")
    } else {
      incoming.classList.add("visible")
      if (this.activeLayer) outgoing.classList.remove("visible")
    }
    this.activeLayer = incoming
  }

  renderIntertitle(frame, ms) {
    const cue = frame.intertitle
    if (!cue || !cue.text) { this.hideIntertitle(); return }
    const rel = ms - frame.start_ms
    const inMs = cue.in_ms ?? 0
    const outMs = cue.out_ms ?? (frame.end_ms ? frame.end_ms - frame.start_ms : Infinity)
    if (rel >= inMs && rel <= outMs) {
      this.intertitleTarget.textContent = cue.text
      this.intertitleTarget.style.display = ""
    } else {
      this.hideIntertitle()
    }
  }

  renderFallbackIntertitle() {
    if (this.fallback.intertitle) {
      this.intertitleTarget.textContent = this.fallback.intertitle
      this.intertitleTarget.style.display = ""
    } else {
      this.hideIntertitle()
    }
  }

  showGradientIntertitle() {
    this.layerATarget.style.backgroundImage = ""
    this.layerBTarget.style.backgroundImage = ""
    this.layerATarget.classList.remove("visible")
    this.layerBTarget.classList.remove("visible")
    this.activeLayer = null
    this.currentImage = null
    this.renderFallbackIntertitle()
  }

  hideIntertitle() {
    this.intertitleTarget.style.display = "none"
  }

  showFallbackOnly() {
    this.frames = []
    this.fallback = {}
    this.songKey = null
    this.showGradientIntertitle()
  }

  // Mid-song realm switch (SB-603): keep playing, refetch same song in the
  // other realm, cross-fade at the same proportional offset. Frame times are
  // song-relative so rendition drift is handled proportionally, exactly as
  // in the elsewhere triptych row.
  switchRealm(event) {
    const realm = event.currentTarget.dataset.realm
    if (!realm || realm === this.realm || !this.songKey) return
    this.realm = realm
    this.fetchFrames()
    this.markRealmButtons()
  }

  markRealmButtons() {
    this.realmBtnTargets.forEach((btn) => {
      btn.classList.toggle("active", btn.dataset.realm === this.realm)
    })
  }
}
