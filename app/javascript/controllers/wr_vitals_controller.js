import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  connect() {
    this.updateMetrics()
  }

  updateMetrics() {
    const bars = this.element.querySelectorAll(".wr-vital__bar")
    bars.forEach(bar => {
      bar.addEventListener("transitionend", () => {
        bar.style.opacity = "0.85"
      })
    })
  }
}
