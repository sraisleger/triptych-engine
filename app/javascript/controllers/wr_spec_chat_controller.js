import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["thread", "form", "input"]

  connect() {
    this.scrollToBottom()
  }

  scrollToBottom() {
    if (this.hasThreadTarget) {
      this.threadTarget.scrollTop = this.threadTarget.scrollHeight
    }
  }

  async submit(e) {
    if (e) e.preventDefault()
    const message = this.inputTarget.value.trim()
    if (!message) return

    const formData = new FormData(this.formTarget)

    this.appendBubble("user", message)
    this.inputTarget.value = ""
    this.showTyping()

    try {
      const response = await fetch(this.formTarget.action, {
        method: "POST",
        body: formData,
        headers: { "Accept": "application/json" }
      })
      const data = await response.json()

      this.hideTyping()

      if (data.error) {
        this.appendBubble("assistant", "Error: " + data.error)
      } else {
        this.appendBubble("assistant", data.message)
      }

      this.updateProgress(data)
    } catch (err) {
      this.hideTyping()
      this.appendBubble("assistant", "Connection error. Please try again.")
    }
  }

  appendBubble(role, content) {
    const bubble = document.createElement("div")
    bubble.className = `wr-chat-bubble wr-chat-bubble--${role}`
    bubble.innerHTML = `<div class="wr-chat-bubble__role">${role === "user" ? "You" : "Architect"}</div><div>${this.escapeHtml(content)}</div>`
    this.threadTarget.appendChild(bubble)
    this.scrollToBottom()
  }

  showTyping() {
    const typing = document.createElement("div")
    typing.className = "wr-typing"
    typing.id = "architect-typing"
    typing.innerHTML = `<span>The Architect is thinking</span><span class="wr-typing__dots"><span class="wr-typing__dot"></span><span class="wr-typing__dot"></span><span class="wr-typing__dot"></span></span>`
    this.threadTarget.appendChild(typing)
    this.scrollToBottom()
  }

  hideTyping() {
    const typing = document.getElementById("architect-typing")
    if (typing) typing.remove()
  }

  updateProgress(data) {
    const bar = document.querySelector(".wr-progress__bar")
    if (bar && data.progress != null) {
      bar.style.width = data.progress + "%"
    }
    const progressText = document.querySelector(".wr-text-sm.wr-text-muted:last-of-type")
    if (progressText && data.progress != null) {
      progressText.textContent = data.progress + "%"
    }
  }

  escapeHtml(text) {
    const div = document.createElement("div")
    div.textContent = text
    return div.innerHTML
  }
}
