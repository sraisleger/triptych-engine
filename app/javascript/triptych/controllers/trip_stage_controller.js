import { Controller } from "@hotwired/stimulus"
import { mapPosition } from "controllers/station_sync"

// TripStage — the visual half of /trip/stage. Audio, lanes, tuning and
// feedback stay in the host `radio-player` controller on the same element;
// this one listens to its `dial` event and dresses the room: plate crossfade,
// tarot card deal, ambient light, album-driven styleset, keyboard map.
export default class extends Controller {
  static targets = ["plateA", "plateB", "ambA", "ambB", "hand", "card", "cardImg", "cardNames", "leaf", "setChip", "gate", "cover", "enter", "enterLabel"]
  static values = { sets: Object, set: String, locked: Boolean, slots: Array }

  connect() {
    this.flip = false
    this.onKey = this.onKey.bind(this)
    this.onMedia = () => { this.element.dataset.playing = this.anyPlaying() }
    this.observeLog()
    this.picked = null
    this.preview = null
    document.addEventListener("keydown", this.onKey)
    this.element.addEventListener("play", this.onMedia, true)
    this.element.addEventListener("pause", this.onMedia, true)
    this.element.addEventListener("ended", this.onMedia, true)
  }

  disconnect() {
    if (this.logObserver) this.logObserver.disconnect()
    this.stopPreview()
    window.clearTimeout(this._settle)
    document.removeEventListener("keydown", this.onKey)
    this.element.removeEventListener("play", this.onMedia, true)
    this.element.removeEventListener("pause", this.onMedia, true)
    this.element.removeEventListener("ended", this.onMedia, true)
  }

  get radio() {
    return this.application.getControllerForElementAndIdentifier(this.element, "radio-player")
  }

  anyPlaying() {
    return [...this.element.querySelectorAll("audio")].some((a) => !a.paused && !a.ended)
  }

  // ---------- running order: the major arcana as a thumbnail per song ----------

  observeLog() {
    const log = this.element.querySelector('[data-radio-player-target~="log"]')
    if (!log) return
    this.logObserver = new MutationObserver(() => this.decorateLog(log))
    this.logObserver.observe(log, { childList: true })
    this.decorateLog(log)
  }

  decorateLog(log) {
    const radio = this.radio
    const lane = radio && radio.lanes[radio.laneIdx]
    if (!lane) return
    log.querySelectorAll(".wl-slot-button").forEach((btn) => {
      if (btn.querySelector(".tp-thumb")) return
      const item = lane.items[Number(btn.dataset.index)]
      const major = item && item.art && item.art.cards.find((c) => c.kind === "major")
      const img = document.createElement("img")
      img.className = "tp-thumb" + (major ? "" : " none")
      img.alt = ""
      img.loading = "lazy"
      img.decoding = "async"
      if (major) { img.src = major.thumb || major.img; img.title = major.name }
      btn.insertBefore(img, btn.querySelector(".wl-slot-main"))
    })
  }

  // ---------- gate: pick a cover, preview it, confirm ----------

  get inGate() {
    return this.element.dataset.view === "gate"
  }

  // First click selects the cover, starts its preview loop and offers the
  // confirm button. Clicking the selected cover again confirms.
  pick({ currentTarget, params }) {
    if (this.picked === params.index && !currentTarget.disabled) return this.enter()
    this.select(currentTarget, params.index)
  }

  select(cover, idx) {
    this.picked = idx
    this.coverTargets.forEach((c) => c.setAttribute("aria-pressed", String(c === cover)))
    this.gateTarget.dataset.picked = cover.dataset.slot
    if (!this.lockedValue && cover.dataset.set) this.applySet(cover.dataset.set)
    const radio = this.radio
    const lane = radio && radio.lanes[idx]
    this.enterLabelTarget.textContent = lane ? `enter ${lane.short || lane.name}` : "enter"
    this.enterTarget.tabIndex = 0
    const r = cover.getBoundingClientRect()
    this.enterTarget.style.left = `${r.left + r.width / 2}px`
    this.startPreview(lane)
  }

  // The cover-screen preview is each album's track 0 (the same song on all
  // three albums, which also closes the album). Switching covers keeps the
  // song's place — the new version joins at the mapped position under a short
  // burst of tuning static — and the loop plays until the listener enters.
  startPreview(lane) {
    const item = lane && (lane.items.find((i) => i.preview && i.url) || lane.items.find((i) => i.kind !== "break" && i.url))
    if (!item) return
    const prev = this.preview
    if (prev && prev.item === item) return
    const radio = this.radio
    const audio = new Audio()
    audio.preload = "auto"
    audio.loop = true
    audio.volume = 0
    audio.src = item.url
    if (prev) audio.currentTime = mapPosition(prev.item.sync, item.sync, prev.audio.currentTime)
    this.preview = { audio, item }
    if (prev) {
      if (radio) radio.triggerTunerBurst(0.8 + Math.random() * 0.7, 1, 0.28)
      this.retire(prev.audio, 800)
    } else if (radio) {
      radio.preloadTunerSample()
    }
    audio.play().then(() => this.fadePreview(audio, 0.8, prev ? 700 : 900)).catch(() => {})
  }

  retire(audio, ms) {
    const kill = () => { audio.pause(); audio.removeAttribute("src"); audio.load() }
    this.fadePreview(audio, 0, ms, kill)
  }

  fadePreview(audio, to, ms, done) {
    window.clearInterval(audio._fade)
    const from = audio.volume
    const t0 = performance.now()
    audio._fade = window.setInterval(() => {
      const k = Math.min(1, (performance.now() - t0) / ms)
      audio.volume = from + (to - from) * k
      if (k === 1) { window.clearInterval(audio._fade); if (done) done() }
    }, 40)
  }

  stopPreview(immediate = false) {
    const prev = this.preview
    if (!prev) return
    this.preview = null
    if (immediate) {
      window.clearInterval(prev.audio._fade)
      prev.audio.pause(); prev.audio.removeAttribute("src"); prev.audio.load()
    } else this.retire(prev.audio, 700)
  }

  enter() {
    if (this.picked == null) return
    const radio = this.radio
    this.stopPreview()
    this.element.dataset.view = "stage"
    if (radio) {
      if (radio.laneIdx === this.picked) { if (!this.anyPlaying()) radio.toggle() } else radio.tuneLane(this.picked, { fresh: true })
    }
  }

  showGate() {
    const radio = this.radio
    if (radio && this.anyPlaying()) radio.toggle()
    this.picked = null
    delete this.gateTarget.dataset.picked
    this.coverTargets.forEach((c) => c.setAttribute("aria-pressed", "false"))
    this.enterTarget.tabIndex = -1
    this.element.dataset.view = "gate"
    window.scrollTo({ top: 0 })
  }

  // ---------- lanes ----------

  tune({ params }) {
    this.tuneIndex(params.index)
  }

  tuneIndex(idx) {
    const radio = this.radio
    if (radio == null || idx == null) return
    if (radio.laneIdx === idx) radio.toggle()
    else radio.tuneLane(idx)
  }

  // ---------- radio-player:dial ----------

  dial({ detail }) {
    const { item, lane } = detail
    if (!lane) return
    this.markLeaf(lane.slot)
    if (!this.lockedValue && lane.set) this.applySet(lane.set)

    const art = item && item.art
    const src = (art && art.plate) || lane.cover
    if (src) this.showPlate(src)
    this.dealCard(art)
    window.setTimeout(() => this.scrollToCurrent(), 120)
  }

  scrollToCurrent() {
    const log = this.element.querySelector('[data-radio-player-target~="log"]')
    const cur = log && log.querySelector(".wl-slot-button.current")
    if (!cur) return
    log.scrollTo({ top: cur.offsetTop - log.offsetTop - log.clientHeight / 3, behavior: "smooth" })
  }

  markLeaf(slot) {
    this.leafTargets.forEach((el) => el.classList.toggle("active", el.dataset.slot === slot))
  }

  showPlate(src) {
    this.flip = !this.flip
    const [on, off] = this.flip ? ["plateB", "plateA"] : ["plateA", "plateB"]
    const [aOn, aOff] = this.flip ? ["ambB", "ambA"] : ["ambA", "ambB"]
    const incoming = this[`${on}Target`]
    if (incoming.getAttribute("src") === src) return this.flip = !this.flip
    const swap = () => {
      incoming.classList.add("on")
      this[`${off}Target`].classList.remove("on")
      this[`${aOn}Target`].classList.add("on")
      this[`${aOff}Target`].classList.remove("on")
    }
    incoming.classList.remove("on")
    incoming.onload = swap
    incoming.src = src
    this[`${aOn}Target`].src = src
    if (incoming.complete && incoming.naturalWidth) swap()
  }

  dealCard(art) {
    const cards = (art && art.cards) || []
    this.cardTargets.forEach((c) => c.classList.remove("up"))
    this.handTarget.classList.remove("settled")
    window.clearTimeout(this._deal)
    window.clearTimeout(this._settle)
    this.handTarget.classList.toggle("has-hand", cards.length > 0)
    this.cardNamesTarget.replaceChildren()
    if (!cards.length) return
    this._deal = window.setTimeout(() => {
      cards.forEach((c, i) => {
        const img = this.cardImgTargets[i]
        const el = this.cardTargets[i]
        if (!img || !el) return
        const show = () => el.classList.add("up")
        img.onload = show
        img.src = c.thumb || c.img
        if (img.complete && img.naturalWidth) show()
      })
      cards.forEach((c) => {
        const span = document.createElement("span")
        if (c.kind === "major" && !c.matched) span.className = "stand"
        const b = document.createElement("b")
        b.textContent = c.kind === "major" && !c.matched ? "stand-in" : c.kind
        span.append(b, ` ${c.name}`)
        this.cardNamesTarget.appendChild(span)
      })
    }, 450)
    const reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches
    this._settle = window.setTimeout(() => this.handTarget.classList.add("settled"), reduced ? 600 : 3600)
  }

  // ---------- style ----------

  pickSet({ currentTarget }) {
    const key = currentTarget.dataset.setKey
    if (key === "auto") {
      this.lockedValue = false
      const lane = this.radio && this.radio.lanes[this.radio.laneIdx]
      this.applySet((lane && lane.set) || "night")
    } else {
      this.lockedValue = true
      this.applySet(key)
    }
    this.paintChips(key)
  }

  paintChips(active) {
    this.setChipTargets.forEach((c) => c.setAttribute("aria-pressed", String(c.dataset.setKey === active)))
  }

  applySet(key) {
    if (!this.setsValue[key] || this.element.dataset.set === key) return
    this.element.dataset.set = key
    this.setValue = key
    if (!document.querySelector(`link[data-set-fonts="${key}"]`)) {
      const link = document.createElement("link")
      link.rel = "stylesheet"
      link.href = this.setsValue[key]
      link.dataset.setFonts = key
      document.head.appendChild(link)
    }
    if (!this.lockedValue) this.paintChips("auto")
  }

  cycleSet() {
    const keys = Object.keys(this.setsValue)
    const next = keys[(keys.indexOf(this.element.dataset.set) + 1) % keys.length]
    this.lockedValue = true
    this.applySet(next)
    this.paintChips(next)
  }

  // ---------- keyboard ----------

  // lanes run horizontally: step to the neighbouring station, wrapping
  stepLane(dir) {
    const radio = this.radio
    const lanes = this.slotsValue.filter((i) => i != null)
    if (!radio || lanes.length < 2) return
    const cur = lanes.indexOf(radio.laneIdx)
    this.tuneIndex(lanes[(cur + dir + lanes.length) % lanes.length])
  }

  onKey(e) {
    if (e.metaKey || e.ctrlKey || e.altKey) return
    if (e.target.closest("input, textarea, select, [contenteditable]")) return
    const radio = this.radio
    if (!radio) return
    if (this.inGate) return this.onGateKey(e)
    const onButton = !!e.target.closest("button, a")
    const handled = (fn) => { e.preventDefault(); fn() }

    if (e.key === " " && !onButton) return handled(() => radio.toggle())
    switch (e.key) {
      case "ArrowDown": return handled(() => radio.next())
      case "ArrowUp": return handled(() => radio.prev())
      case "ArrowRight": return handled(() => this.stepLane(1))
      case "ArrowLeft": return handled(() => this.stepLane(-1))
      case "k": return handled(() => radio.rateUp())
      case "b": return handled(() => radio.rateFav())
      case "x": return handled(() => radio.rateDown())
      case "s": return handled(() => this.cycleSet())
    }
    if (/^[1-5]$/.test(e.key)) {
      const idx = this.slotsValue[Number(e.key) - 1]
      if (idx != null) handled(() => this.tuneIndex(idx))
    }
  }

  onGateKey(e) {
    const covers = this.coverTargets.filter((c) => !c.disabled)
    const cur = covers.findIndex((c) => c.getAttribute("aria-pressed") === "true")
    const choose = (c) => { e.preventDefault(); this.select(c, Number(c.getAttribute("data-triptych--trip-stage-index-param"))) }
    if (e.key === "Enter" && this.picked != null && !e.target.closest("button")) { e.preventDefault(); return this.enter() }
    if (/^[1-3]$/.test(e.key) && this.coverTargets[Number(e.key) - 1] && !this.coverTargets[Number(e.key) - 1].disabled) return choose(this.coverTargets[Number(e.key) - 1])
    if (e.key === "ArrowRight" && covers.length) return choose(covers[(cur + 1) % covers.length])
    if (e.key === "ArrowLeft" && covers.length) return choose(covers[(cur - 1 + covers.length) % covers.length])
  }
}
