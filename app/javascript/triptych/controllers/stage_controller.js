import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  connect() {
    this.boundKeydown = this.onKeydown.bind(this)
    document.addEventListener("keydown", this.boundKeydown)
    this.audio = null

    // Listen for transport controller's audio ready event
    this.element.addEventListener("triptych:audio:ready", ((event) => {
      this.audio = event.detail.audio
    }).bind(this))

    // Also check if audio already exists
    if (this.element._triptychAudio) {
      this.audio = this.element._triptychAudio
    }
  }

  disconnect() {
    document.removeEventListener("keydown", this.boundKeydown)
  }

  onKeydown(event) {
    // Don't intercept if typing in an input
    if (event.target.tagName === "INPUT" || event.target.tagName === "TEXTAREA") return

    switch (event.key) {
      case " ":
        event.preventDefault()
        this.togglePlay()
        break
      case "ArrowLeft":
        event.preventDefault()
        this.selectPrevSlot()
        break
      case "ArrowRight":
        event.preventDefault()
        this.selectNextSlot()
        break
      case "ArrowUp":
        event.preventDefault()
        this.prevSection()
        break
      case "ArrowDown":
        event.preventDefault()
        this.nextSection()
        break
      case "Enter":
        event.preventDefault()
        this.commitSelectedSlot()
        break
      case "Escape":
        event.preventDefault()
        this.cancelSplice()
        break
      case "1":
        this.commitSlot(0)
        break
      case "2":
        this.commitSlot(1)
        break
      case "3":
        this.commitSlot(2)
        break
      case "4":
        this.commitSlot(3)
        break
    }
  }

  togglePlay() {
    if (!this.audio) return
    if (this.audio.paused) {
      this.audio.play()
    } else {
      this.audio.pause()
    }
  }

  selectSlot(index) {
    const slots = document.querySelectorAll(".deal-slot")
    slots.forEach((s, i) => s.classList.toggle("keyboard-selected", i === index))
    this.selectedSlot = index
  }

  selectPrevSlot() {
    const idx = this.selectedSlot || 0
    this.selectSlot(Math.max(0, idx - 1))
  }

  selectNextSlot() {
    const slots = document.querySelectorAll(".deal-slot")
    const idx = this.selectedSlot || 0
    this.selectSlot(Math.min(slots.length - 1, idx + 1))
  }

  commitSelectedSlot() {
    if (this.selectedSlot === undefined) return
    this.commitSlot(this.selectedSlot)
  }

  commitSlot(index) {
    const slots = document.querySelectorAll(".deal-slot")
    const slot = slots[index]
    if (!slot || slot.classList.contains("empty")) return
    const commitBtn = slot.querySelector(".slot-commit")
    if (commitBtn) commitBtn.click()
  }

  cancelSplice() {
    const sessionId = this.element.dataset.triptychTransportSessionId
    if (!sessionId) return
    fetch(`/trip/sessions/${sessionId}/splice`, { method: "DELETE" })
  }

  prevSection() {
    if (!this.audio) return
    const sections = document.querySelectorAll("[data-start-time]")
    let prev = null
    sections.forEach(el => {
      const start = parseFloat(el.dataset.startTime)
      if (start < this.audio.currentTime - 0.5) prev = el
    })
    if (prev) this.audio.currentTime = parseFloat(prev.dataset.startTime)
  }

  nextSection() {
    if (!this.audio) return
    const sections = document.querySelectorAll("[data-start-time]")
    for (const el of sections) {
      const start = parseFloat(el.dataset.startTime)
      if (start > this.audio.currentTime + 0.5) {
        this.audio.currentTime = start
        break
      }
    }
  }
}
