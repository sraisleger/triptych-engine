import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [
    "telemetryLine", "trackRack", "targetBadge", "trackRow",
    "captureName", "captureRole", "captureKind",
    "roleFilterBtn", "presetList", "presetRow",
    "presetInspector", "deployActions",
    "deltaBanner", "deltaLines", "turnStream",
    "promptInput", "modelSelect", "syncCheckbox", "sendBtn", "statusLine",
    "controlsDrawer", "controlInput", "valueBadge",
    "midiKind", "midiSection", "midiStartBar", "midiBars", "midiRoot", "midiScale", "midiResult"
  ]

  static values = {
    sessionId: String,
    presets: Object,
    selectedTrackIndex: String,
    selectedTrackName: String,
    selectedPresetId: String
  }

  switchSession(event) {
    const url = event.currentTarget.value
    if (url) window.location.href = url
  }

  selectTrack(event) {
    const el = event.currentTarget
    this.selectedTrackIndexValue = el.dataset.trackIndex
    this.selectedTrackNameValue = el.dataset.trackName

    this.trackRowTargets.forEach((row) => row.classList.toggle("is-active", row === el))
    if (this.hasTargetBadgeTarget) {
      this.targetBadgeTarget.textContent = `TARGET: ${el.dataset.trackName}`
    }
    if (this.hasCaptureNameTarget && !this.captureNameTarget.value) {
      this.captureNameTarget.placeholder = `${el.dataset.trackName} Chain`
    }
  }

  filterPresets(event) {
    const role = event.currentTarget.dataset.role
    this.roleFilterBtnTargets.forEach((b) => b.classList.toggle("active", b.dataset.role === role))
    this.presetRowTargets.forEach((row) => {
      const show = role === "all" || row.dataset.role === role
      row.classList.toggle("hidden", !show)
    })
  }

  selectPreset(event) {
    const id = event.currentTarget.dataset.presetId
    this.selectedPresetIdValue = id
    this.presetRowTargets.forEach((row) => row.classList.toggle("is-active", row.dataset.presetId === id))

    const preset = (this.presetsValue || {})[id]
    if (!preset || !this.hasPresetInspectorTarget) return

    const manifest = preset.fx_manifest || []
    if (manifest.length === 0) {
      this.presetInspectorTarget.innerHTML = `<div class="fx-block"><div class="fx-block-title">${this.esc(preset.name)}</div><div class="empty-hint">Chunk-only or empty manifest.</div></div>`
    } else {
      this.presetInspectorTarget.innerHTML = manifest.map((fx, fxIdx) => {
        const params = (fx.params || []).slice(0, 12).map((p) => `
          <div class="param-row">
            <span class="param-name" title="${this.esc(p.name)}">${this.esc(p.name)}</span>
            <span class="param-fmt tabular">${this.esc(p.formatted || "")}</span>
            <input type="number" step="0.01" min="0" max="1" value="${Number(p.normalized || 0).toFixed(2)}"
              class="cyc-input tabular" data-override-key="${fxIdx}:${p.index}" data-orig="${Number(p.normalized || 0).toFixed(2)}" />
          </div>
        `).join("")
        return `<div class="fx-block"><div class="fx-block-title">${this.esc(fx.name)}</div>${params}</div>`
      }).join("")
    }

    if (this.hasDeployActionsTarget) this.deployActionsTarget.classList.remove("hidden")
  }

  async syncReaper() {
    this.setStatus("Syncing live REAPER state & computing ProjectDiffer delta…")
    const res = await this.postJson(`/trip/production/${this.sessionIdValue}/sync`, { commit: false })
    if (res.ok) {
      this.renderSnapshot(res.snapshot)
      this.renderDiff(res.diff)
      this.setStatus(res.online ? "REAPER synced." : "REAPER offline — showing cached snapshot.")
    } else {
      this.setStatus(`Sync error: ${res.error}`)
    }
  }

  async undoReaper() {
    this.setStatus("Sending Edit: Undo (40029) to REAPER…")
    const res = await this.postJson(`/trip/production/${this.sessionIdValue}/undo`, {})
    if (res.ok) {
      this.renderSnapshot(res.snapshot)
      this.setStatus("REAPER Undo executed.")
    } else {
      this.setStatus(`Undo error: ${res.error}`)
    }
  }

  async capturePreset() {
    const trackRef = this.selectedTrackIndexValue || "0"
    const name = this.hasCaptureNameTarget ? this.captureNameTarget.value.trim() : ""
    const role = this.hasCaptureRoleTarget ? this.captureRoleTarget.value : "general"
    const kind = this.hasCaptureKindTarget ? this.captureKindTarget.value : "fx_chain"

    this.setStatus(`Capturing ${kind} from ${this.selectedTrackNameValue || trackRef}…`)
    const res = await this.postJson(`/trip/production/${this.sessionIdValue}/capture_preset`, {
      track_ref: trackRef,
      name: name || `${this.selectedTrackNameValue || "Track"} ${kind}`,
      target_role: role,
      kind: kind
    })
    if (res.ok) {
      this.setStatus(`Captured preset '${res.preset.name}' (${res.preset.plugins.length} FX).`)
      window.location.reload()
    } else {
      this.setStatus(`Capture failed: ${res.error}`)
    }
  }

  async applySelectedPreset(event) {
    if (!this.selectedPresetIdValue) return
    const mode = event.currentTarget.dataset.mode || "replace"
    const trackRef = this.selectedTrackIndexValue || "0"
    const overrides = {}

    if (this.hasPresetInspectorTarget) {
      this.presetInspectorTarget.querySelectorAll("input[data-override-key]").forEach((inp) => {
        if (inp.value !== inp.dataset.orig) {
          overrides[inp.dataset.overrideKey] = parseFloat(inp.value)
        }
      })
    }

    this.setStatus(`Applying preset (${mode}) to ${this.selectedTrackNameValue || trackRef}…`)
    const res = await this.postJson(`/trip/production/${this.sessionIdValue}/apply_preset`, {
      preset_ref: this.selectedPresetIdValue,
      track_ref: trackRef,
      mode: mode,
      param_overrides: overrides
    })
    if (res.ok) {
      this.renderSnapshot(res.snapshot)
      this.setStatus(`Applied '${res.result.preset}' via ${res.result.applied_via} (${res.result.overrides_applied} override(s)).`)
    } else {
      this.setStatus(`Apply failed: ${res.error}`)
    }
  }

  async scaffoldTake() {
    this.setStatus("Scaffolding Take BPM, markers, tracks & stems into REAPER…")
    const res = await this.postJson(`/trip/production/${this.sessionIdValue}/scaffold`, {})
    if (res.ok) {
      this.renderSnapshot(res.snapshot)
      this.setStatus(`Scaffolded Take #${res.result.take_id}: ${res.result.markers_created} markers, ${res.result.stems_inserted.length} stems.`)
    } else {
      this.setStatus(`Scaffold failed: ${res.error}`)
    }
  }

  async generateMidi() {
    const payload = {
      track_ref: this.selectedTrackIndexValue || "0",
      kind: this.hasMidiKindTarget ? this.midiKindTarget.value : "chord_progression",
      section_name: this.hasMidiSectionTarget ? this.midiSectionTarget.value : "",
      start_bar: this.hasMidiStartBarTarget ? this.midiStartBarTarget.value : 1,
      bars: this.hasMidiBarsTarget ? this.midiBarsTarget.value : 4,
      root: this.hasMidiRootTarget ? this.midiRootTarget.value : "C",
      scale: this.hasMidiScaleTarget ? this.midiScaleTarget.value : "minor"
    }
    this.setStatus(`Generating ${payload.kind} MIDI on ${this.selectedTrackNameValue || payload.track_ref}…`)
    const res = await this.postJson(`/trip/production/${this.sessionIdValue}/midi`, payload)
    if (res.ok) {
      this.renderSnapshot(res.snapshot)
      const msg = `Inserted ${res.result.notes_inserted} notes (${res.result.start_sec}s–${res.result.end_sec}s @ ${res.result.bpm} BPM).`
      if (this.hasMidiResultTarget) this.midiResultTarget.textContent = msg
      this.setStatus(msg)
    } else {
      if (this.hasMidiResultTarget) this.midiResultTarget.textContent = res.error
      this.setStatus(`MIDI error: ${res.error}`)
    }
  }

  async captureMidiPattern() {
    const trackRef = this.selectedTrackIndexValue || "0"
    this.setStatus(`Capturing MIDI pattern from ${this.selectedTrackNameValue || trackRef}…`)
    const res = await this.postJson(`/trip/production/${this.sessionIdValue}/midi`, {
      action_kind: "capture",
      track_ref: trackRef
    })
    if (res.ok) {
      const msg = `Captured ${res.result.note_count} MIDI notes from item #0.`
      if (this.hasMidiResultTarget) this.midiResultTarget.textContent = msg
      this.setStatus(msg)
    } else {
      this.setStatus(`Capture pattern failed: ${res.error}`)
    }
  }

  async distillWorkflow() {
    this.setStatus("Distilling Co-Pilot session into a Vybz::Recipe workflow…")
    const res = await this.postJson(`/trip/production/${this.sessionIdValue}/distill_workflow`, {})
    if (res.ok) {
      this.setStatus(`Workflow '${res.workflow.slug}' saved (${res.workflow.step_count} steps).`)
      window.location.reload()
    } else {
      this.setStatus(`Distill failed: ${res.error}`)
    }
  }

  async runCanary(event) {
    const wfId = event.currentTarget.dataset.wfId
    this.setStatus("Running 1-song Canary Gate…")
    const res = await this.postJson(`/trip/production/workflows/${wfId}/canary`, { sync: true })
    if (res.ok) {
      this.setStatus(`Canary ${res.run.status} (canary_status=${res.workflow.canary_status}).`)
      window.location.reload()
    } else {
      this.setStatus(`Canary error: ${res.error}`)
    }
  }

  async approveCanary(event) {
    const wfId = event.currentTarget.dataset.wfId
    const res = await this.postJson(`/trip/production/workflows/${wfId}/approve`, {})
    if (res.ok) {
      this.setStatus(`Canary approved for '${res.workflow.slug}' — batch replay unlocked.`)
      window.location.reload()
    } else {
      this.setStatus(`Approve error: ${res.error}`)
    }
  }

  async runBatch(event) {
    const wfId = event.currentTarget.dataset.wfId
    this.setStatus("Dispatching batch replay (:reaper_bridge)…")
    const res = await this.postJson(`/trip/production/workflows/${wfId}/batch`, {})
    if (res.ok) {
      this.setStatus(`Batch run queued for ${res.run.take_count} takes.`)
    } else {
      this.setStatus(`Batch error: ${res.error}`)
    }
  }

  fillPrompt(event) {
    if (!this.hasPromptInputTarget) return
    this.promptInputTarget.value = event.currentTarget.dataset.prompt || ""
    this.promptInputTarget.focus()
  }

  toggleControlsDrawer() {
    if (this.hasControlsDrawerTarget) this.controlsDrawerTarget.classList.toggle("hidden")
  }

  controlChanged(event) {
    const name = event.target.dataset.controlName
    const val = event.target.value
    this.valueBadgeTargets.forEach((b) => { if (b.dataset.forControl === name) b.textContent = val })
  }

  applyPreset(event) {
    const raw = event.currentTarget.dataset.presetValues
    if (!raw) return
    const values = JSON.parse(raw)
    this.controlInputTargets.forEach((input) => {
      const name = input.dataset.controlName
      if (Object.prototype.hasOwnProperty.call(values, name)) {
        input.value = values[name]
        this.valueBadgeTargets.forEach((b) => { if (b.dataset.forControl === name) b.textContent = values[name] })
      }
    })
  }

  handleComposerKey(event) {
    if ((event.metaKey || event.ctrlKey) && event.key === "Enter") {
      event.preventDefault()
      this.sendTurn()
    }
  }

  async sendTurn() {
    if (!this.hasPromptInputTarget) return
    const prompt = this.promptInputTarget.value.trim()
    if (!prompt) return

    const controls = {}
    this.controlInputTargets.forEach((el) => { controls[el.dataset.controlName] = el.value })
    const sync = this.hasSyncCheckboxTarget ? this.syncCheckboxTarget.checked : false
    const modelSlug = this.hasModelSelectTarget ? this.modelSelectTarget.value : ""

    if (this.hasSendBtnTarget) this.sendBtnTarget.disabled = true
    this.setStatus(`Dispatching turn (${modelSlug || "default"})…`)
    this.appendTurnHtml("PRODUCER", prompt, "succeeded")
    this.promptInputTarget.value = ""

    const res = await this.postJson(`/trip/production/${this.sessionIdValue}/turns`, {
      prompt,
      controls,
      sync,
      model_slug: modelSlug
    })

    if (!res.ok) {
      this.setStatus(`Turn error: ${res.error}`)
      if (this.hasSendBtnTarget) this.sendBtnTarget.disabled = false
      return
    }

    if (res.async) {
      this.pollTurn(res.turn.id)
    } else {
      this.renderTurnResult(res.turn)
      if (res.snapshot) this.renderSnapshot(res.snapshot)
      if (this.hasSendBtnTarget) this.sendBtnTarget.disabled = false
      this.setStatus(`Turn #${res.turn.seq} complete (${res.turn.duration_ms || 0}ms).`)
    }
  }

  async pollTurn(turnId) {
    const resp = await fetch(`/trip/production/${this.sessionIdValue}/turns/${turnId}`, {
      headers: { "Accept": "application/json" }
    })
    const data = await resp.json()
    if (!data.ok) {
      if (this.hasSendBtnTarget) this.sendBtnTarget.disabled = false
      return
    }

    const t = data.turn
    if (t.status === "queued" || t.status === "running") {
      this.setStatus(`Co-Pilot ${t.status}… (${(t.tool_calls || []).length} tool call(s))`)
      setTimeout(() => this.pollTurn(turnId), 900)
    } else {
      this.renderTurnResult(t)
      if (data.snapshot) this.renderSnapshot(data.snapshot)
      if (this.hasSendBtnTarget) this.sendBtnTarget.disabled = false
      this.setStatus(`Turn #${t.seq} ${t.status} (${t.duration_ms || 0}ms).`)
    }
  }

  renderTurnResult(t) {
    if (!this.hasTurnStreamTarget) return
    const traces = (t.tool_calls || []).map((tc) => `
      <div class="tool-trace">
        <div class="tool-trace-head"><span class="tool-name">⚙ ${this.esc(tc.name)}</span><span class="tool-ms tabular">${tc.duration_ms || 0}ms</span></div>
        <div class="tool-trace-body">args: ${this.esc(JSON.stringify(tc.arguments))}<br>→ ${this.esc(JSON.stringify(tc.result).slice(0, 240))}</div>
      </div>
    `).join("")

    const div = document.createElement("div")
    div.className = `turn-entry is-assistant is-${t.status}`
    div.innerHTML = `
      <div class="turn-meta">
        <span class="role-badge is-amber">CO-PILOT</span>
        <span class="tabular">#${t.seq}</span>
        <span class="status-tag">${this.esc((t.status || "").toUpperCase())}</span>
        ${t.duration_ms ? `<span class="tabular">${t.duration_ms}ms</span>` : ""}
        ${t.undo_label ? `<span class="undo-tag">↶ ${this.esc(t.undo_label)}</span>` : ""}
      </div>
      ${traces}
      <div class="turn-content">${this.esc(t.content || "")}</div>
    `
    this.turnStreamTarget.appendChild(div)
    this.turnStreamTarget.scrollTop = this.turnStreamTarget.scrollHeight
  }

  appendTurnHtml(roleLabel, content, status) {
    if (!this.hasTurnStreamTarget) return
    const div = document.createElement("div")
    div.className = `turn-entry is-user is-${status}`
    div.innerHTML = `
      <div class="turn-meta"><span class="role-badge">${this.esc(roleLabel)}</span><span class="status-tag">${this.esc(status.toUpperCase())}</span></div>
      <div class="turn-content">${this.esc(content)}</div>
    `
    this.turnStreamTarget.appendChild(div)
    this.turnStreamTarget.scrollTop = this.turnStreamTarget.scrollHeight
  }

  renderSnapshot(snap) {
    if (!snap) return
    if (this.hasTelemetryLineTarget) {
      const tracks = snap.tracks || []
      const online = snap.online === true
      const tempo = snap.tempo ? `${Number(snap.tempo).toFixed(1)} BPM` : "— BPM"
      this.telemetryLineTarget.innerHTML = `
        <span class="bridge-dot ${online ? "is-online" : ""}"></span>
        <span class="telemetry-state">${online ? "REAPER ONLINE" : "REAPER OFFLINE"}</span>
        <span class="sep">·</span><span>${this.esc(snap.project_name || "REAPER")}</span>
        <span class="sep">·</span><span class="tabular">${tempo}</span>
        <span class="sep">·</span><span class="tabular">${this.esc(snap.time_sig || "4/4")}</span>
        <span class="sep">·</span><span class="tabular">${tracks.length} TRACKS</span>
      `
    }
  }

  renderDiff(diff) {
    if (!this.hasDeltaBannerTarget || !this.hasDeltaLinesTarget) return
    const lines = (diff && diff.summary_lines) || []
    this.deltaBannerTarget.classList.toggle("hidden", lines.length === 0)
    this.deltaLinesTarget.innerHTML = lines.map((l) => `<div class="delta-item">• ${this.esc(l)}</div>`).join("")
  }

  setStatus(msg) {
    if (this.hasStatusLineTarget) this.statusLineTarget.textContent = msg
  }

  async postJson(url, body) {
    const csrf = document.querySelector("meta[name='csrf-token']")?.content || ""
    const res = await fetch(url, {
      method: "POST",
      headers: { "Content-Type": "application/json", "Accept": "application/json", "X-CSRF-Token": csrf },
      body: JSON.stringify(body)
    })
    return res.json()
  }

  esc(str) {
    return String(str ?? "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;")
  }
}
