import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [
    "writingPane", "revisionPane", "modeBtn", "markdownInput", "titleInput",
    "wordChip", "cascadeBox", "statusLine", "controlInput", "valueBadge",
    "altAlignment", "extSections", "revisionGoal", "aiResults"
  ]

  static values = {
    docId: String,
    links: Object
  }

  navigate(event) {
    const url = event.currentTarget.value
    if (url) window.location.href = url
  }

  setMode(event) {
    const mode = event.currentTarget.dataset.mode
    this.modeBtnTargets.forEach((btn) => btn.classList.toggle("active", btn.dataset.mode === mode))
    if (this.hasWritingPaneTarget) this.writingPaneTarget.classList.toggle("hidden", mode !== "writing")
    if (this.hasRevisionPaneTarget) this.revisionPaneTarget.classList.toggle("hidden", mode !== "revision")
  }

  controlChanged(event) {
    const name = event.target.dataset.controlName
    const val = event.target.value
    this.valueBadgeTargets.forEach((badge) => {
      if (badge.dataset.forControl === name) badge.textContent = val
    })
  }

  applyPreset(event) {
    const raw = event.currentTarget.dataset.presetValues
    if (!raw) return
    const values = JSON.parse(raw)
    this.controlInputTargets.forEach((input) => {
      const name = input.dataset.controlName
      if (Object.prototype.hasOwnProperty.call(values, name)) {
        input.value = values[name]
        this.valueBadgeTargets.forEach((b) => {
          if (b.dataset.forControl === name) b.textContent = values[name]
        })
      }
    })
  }

  collectControls() {
    const controls = {}
    this.controlInputTargets.forEach((el) => {
      controls[el.dataset.controlName] = el.value
    })
    return controls
  }

  inspectWord(event) {
    const el = event.currentTarget
    const wordId = el.dataset.wordId
    const links = (this.linksValue || {})[wordId] || []

    this.wordChipTargets.forEach((chip) => chip.classList.remove("is-linked-peer"))
    el.classList.add("is-linked-peer")

    const peerIds = new Set()
    links.forEach((lk) => {
      peerIds.add(lk.src_id === wordId ? lk.dst_id : lk.src_id)
    })
    this.wordChipTargets.forEach((chip) => {
      if (peerIds.has(chip.dataset.wordId)) chip.classList.add("is-linked-peer")
    })

    if (!this.hasCascadeBoxTarget) return
    const genderBadge = el.dataset.wordGender ? ` · gender=${el.dataset.wordGender}` : ""
    if (links.length === 0) {
      this.cascadeBoxTarget.innerHTML = `<strong>${el.dataset.wordSurface}</strong> (${el.dataset.wordSyllables} syl${genderBadge})<br>No active cross-word links.`
      return
    }

    const items = links.map((lk) => {
      const warn = lk.cascade_warning ? `<br><span style="color:#e08aa5">⚠ ${lk.cascade_warning}</span>` : ""
      return `<div style="margin-top:6px;padding-top:6px;border-top:1px solid rgba(42,58,111,0.4)"><strong>[${lk.kind}]</strong> ${lk.note || lk.label || ""}${warn}</div>`
    }).join("")
    this.cascadeBoxTarget.innerHTML = `<strong>${el.dataset.wordSurface}</strong> (${el.dataset.wordSyllables} syl${genderBadge}) — ${links.length} link(s):${items}`
  }

  async saveDocument() {
    if (!this.docIdValue) return
    this.setStatus("Saving & parsing sections/lines/words…")
    const resp = await this.request(`/trip/lyrics/${this.docIdValue}`, "PATCH", {
      title: this.hasTitleInputTarget ? this.titleInputTarget.value : undefined,
      content: this.hasMarkdownInputTarget ? this.markdownInputTarget.value : undefined,
      controls: this.collectControls()
    })
    if (resp.id) window.location.reload()
  }

  async promoteCanonical() {
    if (!this.docIdValue) return
    const resp = await this.request(`/trip/lyrics/${this.docIdValue}/promote`, "POST", {})
    if (resp.ok) window.location.reload()
  }

  async forkAlt() {
    if (!this.docIdValue) return
    const alignment = this.hasAltAlignmentTarget ? this.altAlignmentTarget.value : "fem_to_masc"
    this.setStatus(`Deriving '${alignment}' alt version…`)
    const resp = await this.request(`/trip/lyrics/${this.docIdValue}/fork_alt`, "POST", {
      alignment,
      controls: this.collectControls()
    })
    if (resp.redirect_url) window.location.href = resp.redirect_url
  }

  async forkExt() {
    if (!this.docIdValue) return
    const raw = this.hasExtSectionsTarget ? this.extSectionsTarget.value : ""
    const extra_sections = raw.split(",").map((s) => s.trim()).filter(Boolean)
    this.setStatus("Composing extended ('ext') arrangement…")
    const resp = await this.request(`/trip/lyrics/${this.docIdValue}/fork_ext`, "POST", {
      extra_sections,
      controls: this.collectControls()
    })
    if (resp.redirect_url) window.location.href = resp.redirect_url
  }

  async runAnalyze() {
    if (!this.docIdValue) return
    this.setStatus("Running single-pass prosody & link analysis…")
    const resp = await this.request(`/trip/lyrics/${this.docIdValue}/analyze`, "POST", {
      controls: this.collectControls()
    })
    if (resp.ok) {
      window.location.reload()
    } else {
      this.setStatus(`Analysis error: ${resp.error}`)
    }
  }

  async runRevise() {
    if (!this.docIdValue) return
    const goal = this.hasRevisionGoalTarget ? this.revisionGoalTarget.value : ""
    this.setStatus("Requesting batched revision candidates…")
    const resp = await this.request(`/trip/lyrics/${this.docIdValue}/revise`, "POST", {
      goal,
      controls: this.collectControls()
    })
    if (this.hasAiResultsTarget) {
      if (resp.ok && resp.result?.suggestions) {
        this.aiResultsTarget.innerHTML = resp.result.suggestions.map((s) =>
          `<div style="margin-top:8px;border-top:1px solid #101a3c;padding-top:6px"><strong>[${s.section} L${(s.line_index || 0) + 1}]</strong><br>${(s.candidates || []).map((c) => `• ${c}`).join("<br>")}</div>`
        ).join("")
        this.setStatus("Batch revision suggestions ready (1 LLM call).")
      } else {
        this.aiResultsTarget.textContent = resp.error || "No suggestions returned."
      }
    }
  }

  setStatus(msg) {
    if (this.hasStatusLineTarget) this.statusLineTarget.textContent = msg
  }

  async request(url, method, body) {
    const csrf = document.querySelector("meta[name='csrf-token']")?.content || ""
    const res = await fetch(url, {
      method,
      headers: { "Content-Type": "application/json", "Accept": "application/json", "X-CSRF-Token": csrf },
      body: JSON.stringify(body)
    })
    return res.json()
  }
}
