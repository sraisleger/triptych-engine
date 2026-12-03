import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["basePrompt", "slotInput", "controlInput", "valueBadge", "compiledOutput", "presetName", "slotsContainer", "statusLine"]
  static values = {
    compileUrl: String,
    presetsUrl: String,
    domain: String
  }

  connect() {
    this.timer = null
  }

  controlChanged(event) {
    const name = event.target.dataset.controlName
    const val = event.target.value
    this.valueBadgeTargets.forEach((badge) => {
      if (badge.dataset.forControl === name) badge.textContent = val
    })
    this.scheduleCompile()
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
    this.scheduleCompile()
  }

  selectTemplate(event) {
    const opt = event.target.selectedOptions[0]
    if (!opt) return
    if (this.hasBasePromptTarget && opt.dataset.body) {
      this.basePromptTarget.value = opt.dataset.body
    }
    if (opt.dataset.controls) {
      const ctrls = JSON.parse(opt.dataset.controls)
      Object.entries(ctrls).forEach(([k, v]) => {
        const input = this.controlInputTargets.find((el) => el.dataset.controlName === k)
        if (input) input.value = v
        this.valueBadgeTargets.forEach((b) => {
          if (b.dataset.forControl === k) b.textContent = v
        })
      })
    }
    this.scheduleCompile()
  }

  scheduleCompile() {
    if (!this.hasCompileUrlValue || !this.compileUrlValue) return
    clearTimeout(this.timer)
    this.timer = setTimeout(() => this.compileNow(), 180)
  }

  collectControls() {
    const controls = {}
    this.controlInputTargets.forEach((el) => {
      controls[el.dataset.controlName] = el.value
    })
    return controls
  }

  collectSlots() {
    const slots = {}
    this.slotInputTargets.forEach((el) => {
      if (el.value && el.value.trim() !== "") {
        slots[el.dataset.slotKey] = el.value
      }
    })
    return slots
  }

  async compileNow() {
    const csrf = document.querySelector("meta[name='csrf-token']")?.content
    const payload = {
      base_prompt: this.hasBasePromptTarget ? this.basePromptTarget.value : "",
      slots: this.collectSlots(),
      controls: this.collectControls(),
      include_skill_memory: true
    }
    const resp = await fetch(this.compileUrlValue, {
      method: "POST",
      headers: { "Content-Type": "application/json", "X-CSRF-Token": csrf || "" },
      body: JSON.stringify(payload)
    })
    const data = await resp.json()
    if (data.compiled_prompt !== undefined && this.hasCompiledOutputTarget) {
      this.compiledOutputTarget.textContent = data.compiled_prompt
      if (this.hasStatusLineTarget) {
        const unresolved = (data.unresolved_slots || []).length
        this.statusLineTarget.textContent = unresolved > 0
          ? `Compiled · ${unresolved} unresolved slot(s): ${data.unresolved_slots.join(", ")}`
          : `Compiled · ${data.compiled_prompt.length} chars`
      }
    }
  }

  async savePreset() {
    if (!this.hasPresetNameTarget || !this.presetNameTarget.value.trim()) return
    const csrf = document.querySelector("meta[name='csrf-token']")?.content
    const resp = await fetch(this.presetsUrlValue, {
      method: "POST",
      headers: { "Content-Type": "application/json", "X-CSRF-Token": csrf || "" },
      body: JSON.stringify({
        name: this.presetNameTarget.value.trim(),
        domain: this.domainValue || "lyrics",
        controls: this.collectControls(),
        slots: this.collectSlots()
      })
    })
    const data = await resp.json()
    if (this.hasStatusLineTarget) {
      this.statusLineTarget.textContent = data.ok ? `Saved preset '${data.preset.name}'` : `Error: ${data.error}`
    }
  }

  copyCompiled() {
    if (!this.hasCompiledOutputTarget) return
    navigator.clipboard?.writeText(this.compiledOutputTarget.textContent)
    if (this.hasStatusLineTarget) this.statusLineTarget.textContent = "Copied compiled prompt to clipboard"
  }
}
