import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  connect() {
    this.element.classList.add("wr-collapsible--open")
  }

  toggle() {
    this.element.classList.toggle("wr-collapsible--open")
  }
}
