import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["cards", "card", "status"]
  static values = { offerUrl: String, drawUrl: String }

  connect() {
    this.offeredCards = []
    this.fetchOffer()
  }

  async fetchOffer() {
    try {
      const res = await fetch(this.offerUrlValue)
      this.offeredCards = await res.json()
    } catch (e) {
      this.statusTarget.textContent = "Could not load cards"
    }
  }

  select(event) {
    const position = parseInt(event.currentTarget.dataset.position, 10)
    const card = this.offeredCards[position]
    if (!card) return

    this.cardTargets.forEach((el, i) => {
      if (i === position) {
        el.classList.add("selected")
        el.classList.remove("dimmed")
      } else {
        el.classList.add("dimmed")
        el.classList.remove("selected")
      }
    })

    this.statusTarget.innerHTML = '<span class="cyc-status">Drawing spread…</span>'
    this.drawSpread(card.name)
  }

  async drawSpread(cardName) {
    try {
      const res = await fetch(this.drawUrlValue, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')?.content || ""
        },
        body: JSON.stringify({ card_name: cardName })
      })

      if (res.ok) {
        const data = await res.json()
        window.location.reload()
      } else {
        const err = await res.json()
        this.statusTarget.innerHTML = `<span class="cyc-error">${err.error || "Draw failed"}</span>`
        this.resetCards()
      }
    } catch (e) {
      this.statusTarget.innerHTML = '<span class="cyc-error">Connection error</span>'
      this.resetCards()
    }
  }

  resetCards() {
    this.cardTargets.forEach((el) => {
      el.classList.remove("selected", "dimmed")
    })
  }
}
