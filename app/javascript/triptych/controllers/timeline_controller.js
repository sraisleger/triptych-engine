import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["timeline"]

  connect() {
    this.audio = null
    this.boundUpdate = this.updateProgress.bind(this)
    this.stageEl = this.element.closest(".stage")

    const onAudioReady = (event) => {
      this.audio = event.detail.audio
      this.audio.addEventListener("timeupdate", this.boundUpdate)
    }

    if (this.stageEl) {
      this.stageEl.addEventListener("triptych:audio:ready", onAudioReady)
      if (this.stageEl._triptychAudio) {
        this.audio = this.stageEl._triptychAudio
        this.audio.addEventListener("timeupdate", this.boundUpdate)
      }
    }
  }

  disconnect() {
    if (this.audio) {
      this.audio.removeEventListener("timeupdate", this.boundUpdate)
    }
  }

  updateProgress() {
    if (!this.audio || !this.hasTimelineTarget) return
    const pct = (this.audio.currentTime / (this.audio.duration || 1)) * 100
    const progress = this.timelineTarget.querySelector(".tl-progress")
    if (progress) progress.style.width = `${pct}%`
  }
}
