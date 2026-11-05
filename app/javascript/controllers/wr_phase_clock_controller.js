import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["segment", "label"]
  static values = { current: String }

  connect() {
    this.updateDisplay()
  }

  updateDisplay() {
    const phases = ["opening", "rising", "middle", "climax", "resolution"]
    const currentIdx = phases.indexOf(this.currentValue)

    this.segmentTargets.forEach((seg, i) => {
      seg.classList.remove("wr-phase-clock__segment--done", "wr-phase-clock__segment--current")
      if (i < currentIdx) seg.classList.add("wr-phase-clock__segment--done")
      if (i === currentIdx) seg.classList.add("wr-phase-clock__segment--current")
    })

    if (this.hasLabelTarget) {
      this.labelTarget.textContent = this.currentValue
    }
  }
}
