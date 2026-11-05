import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { projectId: Number, enabled: Boolean }

  toggle() {
    this.enabledValue = !this.enabledValue
    this.element.classList.toggle("wr-subtext-toggle--on", this.enabledValue)

    const label = this.element.querySelector("span:last-child")
    if (label) {
      label.textContent = `Living Cast: ${this.enabledValue ? 'ON' : 'OFF'}`
    }

    fetch(`/wr/projects/${this.projectIdValue}`, {
      method: "PATCH",
      headers: {
        "Content-Type": "application/json",
        "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]').content
      },
      body: JSON.stringify({ project: { settings: { subtext_enabled: this.enabledValue } } })
    }).catch(() => {
      this.enabledValue = !this.enabledValue
      this.element.classList.toggle("wr-subtext-toggle--on", this.enabledValue)
      if (label) {
        label.textContent = `Living Cast: ${this.enabledValue ? 'ON' : 'OFF'}`
      }
    })
  }
}
