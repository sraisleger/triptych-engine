import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["slider", "anchor", "preview"]
  static values = { characterId: Number }

  connect() {
    this.updateAllAnchors()
  }

  updateAnchor(e) {
    const slider = e.target
    const name = slider.dataset.controlName
    const anchors = JSON.parse(slider.dataset.anchors || "{}")
    const anchorEl = this.anchorTargets.find(a => a.dataset.controlName === name)
    if (!anchorEl) return

    const value = parseFloat(slider.value)
    const anchorText = this.findAnchorText(anchors, value)

    if (anchorText) {
      anchorEl.innerHTML = anchorText
    } else {
      anchorEl.innerHTML = `<span class="wr-text-muted">${value.toFixed(1)}</span>`
    }
  }

  updateAllAnchors() {
    this.sliderTargets.forEach(slider => {
      const name = slider.dataset.controlName
      const anchors = JSON.parse(slider.dataset.anchors || "{}")
      const anchorEl = this.anchorTargets.find(a => a.dataset.controlName === name)
      if (!anchorEl) return

      const value = parseFloat(slider.value)
      const anchorText = this.findAnchorText(anchors, value)

      if (anchorText) {
        anchorEl.innerHTML = anchorText
      } else if (!isNaN(value)) {
        anchorEl.innerHTML = `<span class="wr-text-muted">${value.toFixed(1)}</span>`
      }
    })
  }

  findAnchorText(anchors, value) {
    if (!anchors || Object.keys(anchors).length === 0) return null
    const sortedKeys = Object.keys(anchors).map(Number).sort((a, b) => a - b)
    let closest = null
    let minDist = Infinity

    sortedKeys.forEach(key => {
      const dist = Math.abs(key - value)
      if (dist < minDist) {
        minDist = dist
        closest = key
      }
    })

    return anchors[closest] || anchors[closest.toString()]
  }
}
