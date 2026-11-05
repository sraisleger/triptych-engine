import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["zone", "input"]
  static classes = ["dragover"]

  connect() {
    this.zoneTarget.addEventListener("dragover", this.onDragOver.bind(this))
    this.zoneTarget.addEventListener("dragleave", this.onDragLeave.bind(this))
    this.zoneTarget.addEventListener("drop", this.onDrop.bind(this))
    this.zoneTarget.addEventListener("click", this.onClick.bind(this))
  }

  disconnect() {
    this.zoneTarget.removeEventListener("dragover", this.onDragOver.bind(this))
    this.zoneTarget.removeEventListener("dragleave", this.onDragLeave.bind(this))
    this.zoneTarget.removeEventListener("drop", this.onDrop.bind(this))
    this.zoneTarget.removeEventListener("click", this.onClick.bind(this))
  }

  onDragOver(e) {
    e.preventDefault()
    this.zoneTarget.classList.add("wr-dropzone--dragover")
  }

  onDragLeave(e) {
    e.preventDefault()
    this.zoneTarget.classList.remove("wr-dropzone--dragover")
  }

  onDrop(e) {
    e.preventDefault()
    this.zoneTarget.classList.remove("wr-dropzone--dragover")
    if (e.dataTransfer.files.length > 0) {
      this.inputTarget.files = e.dataTransfer.files
    }
  }

  onClick(e) {
    if (e.target !== this.inputTarget) {
      this.inputTarget.click()
    }
  }
}
