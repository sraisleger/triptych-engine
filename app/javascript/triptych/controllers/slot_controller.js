import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["auditionBtn", "commitBtn"]
  static values = { seamId: String, sessionId: String, role: String }

  connect() {
    this.auditioning = false
    this.auditionAudio = null
  }

  disconnect() {
    this.stopAudition()
  }

  async commit() {
    if (!this.seamIdValue || !this.sessionIdValue) return

    const btn = this.commitBtnTarget
    btn.disabled = true
    btn.textContent = "…"

    try {
      const resp = await fetch(`/trip/sessions/${this.sessionIdValue}/splice`, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')?.content || ""
        },
        body: JSON.stringify({ seam_id: this.seamIdValue, quantize: "section" })
      })

      const data = await resp.json()

      if (data.error) {
        btn.textContent = "✗"
        setTimeout(() => { btn.textContent = "⇄"; btn.disabled = false }, 2000)
      } else {
        btn.textContent = "✓"
        btn.style.color = "var(--amber)"
        this.dispatch("committed", { detail: { seam_id: this.seamIdValue, ...data } })
        this.refreshPanels(data)
        setTimeout(() => { btn.textContent = "⇄"; btn.disabled = false; btn.style.color = "" }, 3000)
      }
    } catch (err) {
      btn.textContent = "✗"
      setTimeout(() => { btn.textContent = "⇄"; btn.disabled = false }, 2000)
    }
  }

  audition() {
    if (this.auditioning) {
      this.stopAudition()
      return
    }

    if (!this.seamIdValue) return

    this.auditioning = true
    this.auditionBtnTarget.classList.add("active")

    // Create second audio element at reduced volume
    this.auditionAudio = new Audio()
    this.auditionAudio.src = `/trip/auditions/${this.seamIdValue}`
    this.auditionAudio.volume = 0.25

    // Duck the main transport
    const mainAudio = document.getElementById("triptych-transport")
    if (mainAudio) {
      this._originalVolume = mainAudio.volume
      mainAudio.volume = this._originalVolume * 0.6
    }

    this.auditionAudio.addEventListener("ended", () => this.stopAudition())
    this.auditionAudio.addEventListener("error", () => this.stopAudition())

    this.auditionAudio.play().catch(() => this.stopAudition())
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

  stopAudition() {
    if (this.auditionAudio) {
      this.auditionAudio.pause()
      this.auditionAudio = null
    }

    // Restore main transport volume
    const mainAudio = this.element.closest(".stage")?._triptychAudio
    if (mainAudio && this._originalVolume !== undefined) {
      mainAudio.volume = this._originalVolume
      this._originalVolume = undefined
    }

    this.auditioning = false
    if (this.hasAuditionBtnTarget) {
      this.auditionBtnTarget.classList.remove("active")
    }
  }
}
