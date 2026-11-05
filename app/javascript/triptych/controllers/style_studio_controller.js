import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["songTitle", "styleLabel", "duration", "songSelect"]
  static values = { sessionId: String }

  connect() {
    this.switching = false
  }

  async switchStyle(event) {
    if (this.switching) return

    const btn = event.currentTarget
    const styleSlug = btn.dataset.styleSlug
    if (!styleSlug || !this.sessionIdValue) return

    // Don't re-switch to current
    if (btn.classList.contains("active")) return

    this.switching = true
    btn.classList.add("loading")

    // Visual feedback
    this.songTitleTarget.classList.add("switching")
    document.querySelectorAll(".style-btn").forEach(b => b.classList.remove("active"))

    try {
      // Capture current playback position before switching
      const audio = this.element._triptychAudio
      const currentTime = audio ? audio.currentTime : 0

      const resp = await fetch(`/trip/sessions/${this.sessionIdValue}/switch_style`, {
        method: "PATCH",
        headers: {
          "Content-Type": "application/json",
          "Accept": "application/json",
          "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')?.content || ""
        },
        body: JSON.stringify({ style_slug: styleSlug, position: currentTime })
      })

      const data = await resp.json()

      if (data.error) {
        console.error("[StyleStudio] switch failed:", data.error)
        btn.classList.remove("loading")
      } else {
        // Update UI
        btn.classList.add("active")
        btn.classList.remove("loading")
        this.styleLabelTarget.textContent = data.style_name || styleSlug.toUpperCase()
        if (data.duration) {
          this.durationTarget.textContent = this.formatDuration(data.duration)
        }

        // Reload playlist via transport controller, passing position to resume at
        this.dispatch("reloadPlaylist", { detail: { stream_url: data.stream_url, position: currentTime } })

        // Update song title if changed
        if (data.work_title) {
          this.songTitleTarget.textContent = data.work_title
        }
      }
    } catch (err) {
      console.error("[StyleStudio] switch request failed:", err)
      btn.classList.remove("loading")
    } finally {
      this.songTitleTarget.classList.remove("switching")
      this.switching = false
    }
  }

  async switchSong(event) {
    if (this.switching) return

    const archetypeKey = event.target.value
    if (!archetypeKey || !this.sessionIdValue) return

    // Find a segmented take for this song and switch to it
    this.switching = true
    this.songTitleTarget.classList.add("switching")

    try {
      // First, get the styles available for this song
      // We need to create a new session with a take from this work, or switch the current take
      // For now, use the create endpoint to start a new session with a take from this work
      const resp = await fetch(`/trip/sessions`, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "Accept": "application/json",
          "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')?.content || ""
        },
        body: JSON.stringify({ archetype_key: archetypeKey })
      })

      if (resp.ok) {
        const data = await resp.json()
        // Redirect to the new session's studio page
        window.location.href = `/trip/sessions/${data.session_id}/studio`
      } else {
        const data = await resp.json()
        console.error("[StyleStudio] song switch failed:", data.error)
      }
    } catch (err) {
      console.error("[StyleStudio] song switch request failed:", err)
    } finally {
      this.songTitleTarget.classList.remove("switching")
      this.switching = false
    }
  }

  formatDuration(seconds) {
    const m = Math.floor(seconds / 60)
    const s = Math.floor(seconds % 60)
    return `${m}:${s.toString().padStart(2, "0")}`
  }
}
