import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  connect() {
    this.scrollToLatest()
    this.element.addEventListener("triptych:ribbon:updated", this.scrollToLatest.bind(this))
  }

  scrollToLatest() {
    if (this.element) {
      this.element.scrollLeft = this.element.scrollWidth
    }
  }
}
