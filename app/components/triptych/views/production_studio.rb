# frozen_string_literal: true

require "json"

module Triptych
  module Views
    # Night Cyclorama Split-Pane Agentic Production Co-Pilot Studio (TAP-024).
    #
    # 3-pane Operate workspace over live REAPER + Triptych Catalog:
    #   Left:   Live REAPER Track Rack (click to target, 1-click Capture FX) + Ear-Tuned Preset Vault
    #   Center: Human-Edit Delta Strip + Chronological Turn Stream (Tool Traces) + Co-Pilot Composer
    #   Right:  Take Scaffolder + Section-Aware MIDI Co-Writer + Preset Parameter Inspector
    class ProductionStudio < Triptych::ApplicationComponent
      def initialize(sessions:, session:, turns:, presets:, works:, controls:, prompt_presets:, snapshot:, diff:, workflows: [])
        @sessions = sessions
        @session = session
        @turns = turns
        @presets = presets
        @workflows = workflows
        @works = works
        @controls = controls
        @prompt_presets = prompt_presets
        @snapshot = snapshot || {}
        @diff = diff || {}
      end

      def view_template
        doctype
        html do
          head { render_head }
          body { render_body }
        end
      end

      private

      def render_head
        title { "Triptych — Production Co-Pilot" }
        meta(name: "viewport", content: "width=device-width, initial-scale=1")
        csrf_meta_tags
        csp_meta_tag
        link(rel: "preconnect", href: "https://fonts.googleapis.com")
        link(rel: "preconnect", href: "https://fonts.gstatic.com", crossorigin: true)
        link(rel: "stylesheet", href: "https://fonts.googleapis.com/css2?family=Saira+Stencil+One&family=IBM+Plex+Mono:wght@400;500;600&display=swap")
        style { raw(Phlex::SGML::SafeValue.new(css)) }
        javascript_importmap_tags
      end

      def render_body
        tracks = Array(@snapshot["tracks"])
        first_track = tracks.first
        presets_json = @presets.each_with_object({}) do |p, h|
          h[p.id] = {
            id: p.id,
            slug: p.slug,
            name: p.name,
            kind: p.kind.to_s,
            target_role: p.target_role,
            summary: p.summary_line,
            fx_manifest: p.payload&.dig("fx_manifest") || []
          }
        end

        div(
          class: "prod-shell",
          "data-controller": "triptych--production",
          "data-triptych--production-session-id-value": @session&.id.to_s,
          "data-triptych--production-presets-value": presets_json.to_json,
          "data-triptych--production-selected-track-index-value": (first_track ? first_track["index"].to_s : "0"),
          "data-triptych--production-selected-track-name-value": (first_track ? first_track["name"].to_s : "Track 1")
        ) do
          render_horizon_header(tracks)
          render_session_bar
          div(class: "prod-grid") do
            render_left_pane(tracks)
            render_center_pane
            render_right_pane
          end
        end
      end

      def render_horizon_header(tracks)
        online = @snapshot["online"] == true
        tempo = @snapshot["tempo"] ? "#{@snapshot['tempo'].to_f.round(1)} BPM" : "— BPM"
        tsig = @snapshot["time_sig"].presence || "4/4"
        proj = @snapshot["project_name"].presence || "REAPER"

        header(class: "horizon-header") do
          div(class: "brand-block") do
            div(class: "studio-title") { "PRODUCTION CO-PILOT" }
            div(class: "bridge-telemetry", "data-triptych--production-target": "telemetryLine") do
              span(class: class_names("bridge-dot", "is-online" => online))
              span(class: "telemetry-state") { online ? "REAPER ONLINE" : "REAPER OFFLINE" }
              span(class: "sep") { "·" }
              span { proj }
              span(class: "sep") { "·" }
              span(class: "tabular") { tempo }
              span(class: "sep") { "·" }
              span(class: "tabular") { tsig }
              span(class: "sep") { "·" }
              span(class: "tabular") { "#{tracks.size} TRACKS" }
            end
          end

          div(class: "header-actions") do
            button(
              type: "button",
              class: "cyc-btn",
              "data-action": "click->triptych--production#syncReaper"
            ) { "SYNC REAPER" }
            button(
              type: "button",
              class: "cyc-btn is-rose",
              "data-action": "click->triptych--production#undoReaper"
            ) { "UNDO (CTRL+Z)" }
            nav(class: "studio-nav") do
              a(href: "/trip", class: "nav-link") { "SPREAD" }
              a(href: "/trip/catalog", class: "nav-link") { "CATALOG" }
              a(href: "/trip/prompts", class: "nav-link") { "PROMPTS" }
              a(href: "/trip/lyrics", class: "nav-link") { "LYRICS" }
              a(href: "/trip/narrative", class: "nav-link") { "NARRATIVE" }
            end
          end
        end
      end

      def render_session_bar
        div(class: "session-bar") do
          div(class: "session-picker") do
            span(class: "cyc-label-inline") { "SESSION:" }
            select(
              class: "cyc-select-inline",
              "data-action": "change->triptych--production#switchSession"
            ) do
              @sessions.each do |s|
                option(value: "/trip/production/#{s.id}", selected: s.id == @session&.id) do
                  plain s.name
                end
              end
            end
            if @session&.work
              span(class: "bound-pill") { "WORK: #{@session.work.title}" }
            end
            if @session&.take
              tk = @session.take
              span(class: "bound-pill is-amber") { "TAKE ##{tk.id} · #{tk.kind.upcase} · #{tk.bpm || '?'} BPM" }
            end
          end

          form(action: "/trip/production/sessions", method: "post", class: "new-session-form") do
            input(type: "hidden", name: "authenticity_token", value: csrf_token_value) if csrf_token_value
            select(name: "work_id", class: "cyc-select-inline") do
              option(value: "") { "— Unbound Session —" }
              @works.each do |w|
                option(value: w.id, selected: @session&.work_id == w.id.to_s) { w.title }
              end
            end
            input(type: "text", name: "name", class: "cyc-input-inline", placeholder: "New session title…")
            button(type: "submit", class: "cyc-btn") { "+ NEW SESSION" }
          end
        end
      end

      def render_left_pane(tracks)
        aside(class: "pane pane-left") do
          div(class: "pane-section") do
            div(class: "pane-head") do
              span(class: "cyc-label") { "LIVE REAPER TRACKS" }
              span(class: "target-readout", "data-triptych--production-target": "targetBadge") do
                tracks.any? ? "TARGET: #{tracks.first['name']}" : "NO TRACKS"
              end
            end

            div(class: "track-rack", "data-triptych--production-target": "trackRack") do
              if tracks.empty?
                div(class: "empty-hint") do
                  "No tracks in snapshot. Start REAPER with Scythe bridge active and click SYNC REAPER, or scaffold a Take."
                end
              else
                tracks.each_with_index do |t, idx|
                  render_track_row(t, active: idx.zero?)
                end
              end
            end

            # Quick ear-tuned capture form bound to selected track
            div(class: "capture-bar") do
              div(class: "cyc-micro") { "CAPTURE SELECTED TRACK FX" }
              div(class: "capture-inputs") do
                input(
                  type: "text",
                  class: "cyc-input",
                  placeholder: "Preset name (e.g. Night Vocal)",
                  "data-triptych--production-target": "captureName"
                )
                select(class: "cyc-select", "data-triptych--production-target": "captureRole") do
                  Production::ROLES.each { |r| option(value: r) { r.tr("_", " ").upcase } }
                end
              end
              div(class: "capture-actions") do
                select(class: "cyc-select", "data-triptych--production-target": "captureKind") do
                  option(value: "fx_chain") { "FULL FX CHAIN" }
                  option(value: "single_fx") { "SINGLE FX (#0)" }
                  option(value: "track_template") { "TRACK TEMPLATE" }
                end
                button(
                  type: "button",
                  class: "cyc-btn is-amber",
                  "data-action": "click->triptych--production#capturePreset"
                ) { "CAPTURE FX" }
              end
            end
          end

          div(class: "pane-section preset-vault-section") do
            div(class: "pane-head") do
              span(class: "cyc-label") { "EAR-TUNED PRESET VAULT (#{@presets.size})" }
            end
            div(class: "role-filter-row") do
              %w[all vocals drums bass master].each do |role|
                button(
                  type: "button",
                  class: class_names("role-pill", "active" => role == "all"),
                  "data-role": role,
                  "data-triptych--production-target": "roleFilterBtn",
                  "data-action": "click->triptych--production#filterPresets"
                ) { role.upcase }
              end
            end

            div(class: "preset-list", "data-triptych--production-target": "presetList") do
              if @presets.empty?
                div(class: "empty-hint") { "No saved presets yet. Dial a track by ear in REAPER and hit CAPTURE FX." }
              else
                @presets.each do |p|
                  button(
                    type: "button",
                    class: "preset-row",
                    "data-preset-id": p.id,
                    "data-role": p.target_role,
                    "data-triptych--production-target": "presetRow",
                    "data-action": "click->triptych--production#selectPreset"
                  ) do
                    div(class: "preset-row-top") do
                      span(class: "preset-name") { p.name }
                      span(class: "kind-tag") { p.kind.to_s.tr("_", " ").upcase }
                    end
                    div(class: "preset-row-meta") do
                      span(class: "role-tag") { p.target_role.upcase }
                      span(class: "plugin-summary") { p.plugin_names.any? ? p.plugin_names.join(" → ") : "No plugins" }
                    end
                  end
                end
              end
            end
          end
        end
      end

      def render_track_row(t, active: false)
        vol_db = Production::ProjectDiffer.to_db(t["vol"])
        fx_names = Array(t["fx_names"])
        div(
          class: class_names("track-row", "is-active" => active),
          "data-track-index": t["index"],
          "data-track-name": t["name"],
          "data-triptych--production-target": "trackRow",
          "data-action": "click->triptych--production#selectTrack"
        ) do
          div(class: "track-row-top") do
            span(class: "track-idx tabular") { "%02d" % (t["index"].to_i + 1) }
            span(class: "track-name") { t["name"] }
            span(class: "track-meters tabular") do
              plain "#{vol_db} · P:#{t['pan'].to_f.round(2)}"
            end
          end
          div(class: "track-row-sub") do
            div(class: "track-flags") do
              span(class: class_names("flag-chip", "is-on-rose" => t["mute"])) { "M" }
              span(class: class_names("flag-chip", "is-on-amber" => t["solo"])) { "S" }
              if fx_names.any?
                fx_names.first(3).each do |fx|
                  span(class: "fx-pill") { fx.sub(/\AVST\d?:\s*/i, "").truncate(18) }
                end
                span(class: "fx-more") { "+#{fx_names.size - 3}" } if fx_names.size > 3
              else
                span(class: "fx-empty") { "dry" }
              end
            end
          end
        end
      end

      def render_center_pane
        main(class: "pane pane-center") do
          # Live human-edit awareness strip
          diff_lines = Array(@diff["summary_lines"])
          div(
            class: class_names("delta-banner", "hidden" => diff_lines.empty?),
            "data-triptych--production-target": "deltaBanner"
          ) do
            div(class: "delta-head") { "REAPER DELTA DETECTED SINCE LAST TURN (AGENT WILL SEE THIS):" }
            div(class: "delta-lines", "data-triptych--production-target": "deltaLines") do
              diff_lines.each { |line| div(class: "delta-item") { "• #{line}" } }
            end
          end

          # Chronological turn stream
          div(class: "turn-stream", "data-triptych--production-target": "turnStream") do
            if @turns.empty?
              div(class: "stream-welcome") do
                div(class: "welcome-title") { "SIDE-BY-SIDE CO-PILOT READY" }
                p(class: "welcome-copy") do
                  "Tweak faders, plugins, or MIDI directly in REAPER at any time — ProjectDiffer automatically injects your manual ear-edits into the next turn, and every agent mutation is wrapped in a single REAPER Undo block."
                end
              end
            else
              @turns.each { |turn| render_turn(turn) }
            end
          end

          # Composer + Quick Chips + Producer Controls Drawer
          div(class: "composer-dock") do
            div(class: "quick-chips") do
              [
                ["Inspect REAPER tracks", "List all REAPER tracks with their current volume, mute/solo state, and FX chains."],
                ["Capture vocal FX", "Capture the FX chain from the Vocal track as an ear-tuned StudioPreset."],
                ["Scaffold Take", "Scaffold the bound Take's BPM, section markers, and stems into REAPER."],
                ["Chorus 16th Arp", "Generate a 4-bar 16th-note arpeggio on a synth track matching the project tempo."]
              ].each do |label, prompt|
                button(
                  type: "button",
                  class: "chip-btn",
                  "data-prompt": prompt,
                  "data-action": "click->triptych--production#fillPrompt"
                ) { label }
              end
              button(
                type: "button",
                class: "chip-btn is-toggle",
                "data-action": "click->triptych--production#toggleControlsDrawer"
              ) { "PRODUCER CONTROLS ▾" }
            end

            div(class: "controls-drawer hidden", "data-triptych--production-target": "controlsDrawer") do
              render Triptych::Panel::PromptDrawer.new(
                controls: @controls,
                presets: @prompt_presets,
                active_values: @session&.active_controls || {},
                stimulus_controller: "triptych--production",
                compact: true
              )
            end

            div(class: "composer-row") do
              textarea(
                class: "composer-input",
                rows: 3,
                placeholder: "Direct the Co-Pilot (e.g. 'Copy Lead Vocal chain to Backing Vocals with Wet at 45%, then generate a minor bassline in Chorus')…  [Cmd/Ctrl+Enter to send]",
                "data-triptych--production-target": "promptInput",
                "data-action": "keydown->triptych--production#handleComposerKey"
              )
              div(class: "composer-actions") do
                select(
                  class: "cyc-select",
                  title: "Active OpenRouter model for this Co-Pilot turn",
                  "data-triptych--production-target": "modelSelect"
                ) do
                  active_model = @session&.model_slug.presence || Triptych::LLM.resolve_model(:assistant)
                  Triptych::LLM.available_models.each do |m|
                    option(value: m, selected: m == active_model) { m }
                  end
                end
                label(class: "sync-toggle") do
                  input(type: "checkbox", checked: false, "data-triptych--production-target": "syncCheckbox")
                  span { "RUN SYNC" }
                end
                button(
                  type: "button",
                  class: "cyc-btn is-amber send-btn",
                  "data-triptych--production-target": "sendBtn",
                  "data-action": "click->triptych--production#sendTurn"
                ) { "SEND TO CO-PILOT" }
              end
            end

            div(class: "status-bar", "data-triptych--production-target": "statusLine") do
              "Ready · Model: #{@session&.model_slug.presence || Triptych::LLM.resolve_model(:assistant)} · Queue: :reaper_bridge · Undo block enabled"
            end
          end
        end
      end

      def render_turn(turn)
        is_user = turn.role == "user"
        div(
          class: class_names("turn-entry", "is-user" => is_user, "is-assistant" => !is_user, "is-#{turn.status}" => true),
          "data-turn-id": turn.id
        ) do
          div(class: "turn-meta") do
            span(class: class_names("role-badge", "is-amber" => !is_user)) { is_user ? "PRODUCER" : "CO-PILOT" }
            span(class: "tabular") { "##{turn.seq}" }
            span(class: "status-tag") { turn.status.upcase }
            span(class: "tabular") { "#{turn.duration_ms}ms" } if turn.duration_ms
            span(class: "undo-tag") { "↶ #{turn.undo_label}" } if turn.undo_label.present?
          end

          diff_lines = Array(turn.reaper_diff_before&.dig("summary_lines"))
          if diff_lines.any?
            div(class: "turn-diff-note") do
              plain "REAPER edits seen: #{diff_lines.join(' · ')}"
            end
          end

          Array(turn.tool_calls).each do |tc|
            div(class: "tool-trace") do
              div(class: "tool-trace-head") do
                span(class: "tool-name") { "⚙ #{tc['name']}" }
                span(class: "tool-ms tabular") { "#{tc['duration_ms']}ms" }
              end
              div(class: "tool-trace-body") do
                plain "args: #{tc['arguments'].to_json}"
                br
                plain "→ #{tc['result'].to_json.truncate(240)}"
              end
            end
          end

          div(class: "turn-content") do
            turn.content.presence || (turn.status == "queued" || turn.status == "running" ? "Thinking & executing against REAPER…" : "")
          end
        end
      end

      def render_right_pane
        take = @session&.take
        sections = take.respond_to?(:sections) ? take.sections.order(:position, :id).to_a : []

        aside(class: "pane pane-right") do
          # 1. Preset Parameter Inspector + Deploy
          div(class: "pane-section") do
            div(class: "pane-head") do
              span(class: "cyc-label") { "PRESET INSPECTOR & DEPLOY" }
            end
            div(class: "inspector-box", "data-triptych--production-target": "presetInspector") do
              div(class: "empty-hint") { "Select a preset from the Vault to inspect its normalized parameters, override values, and deploy to the target track." }
            end
            div(class: "deploy-actions hidden", "data-triptych--production-target": "deployActions") do
              button(
                type: "button",
                class: "cyc-btn is-amber",
                "data-mode": "replace",
                "data-action": "click->triptych--production#applySelectedPreset"
              ) { "APPLY (REPLACE)" }
              button(
                type: "button",
                class: "cyc-btn",
                "data-mode": "append",
                "data-action": "click->triptych--production#applySelectedPreset"
              ) { "APPEND FX" }
            end
          end

          # 2. Take Scaffolder
          div(class: "pane-section") do
            div(class: "pane-head") do
              span(class: "cyc-label") { "TAKE SCAFFOLDER" }
            end
            if take
              div(class: "take-meta") do
                div { "Take ##{take.id} (#{take.kind.upcase}) · #{take.bpm || 120} BPM" }
                div(class: "take-sub") { "#{sections.size} sections · #{take.stems.count} stems" }
              end
              button(
                type: "button",
                class: "cyc-btn is-amber full-btn",
                "data-action": "click->triptych--production#scaffoldTake"
              ) { "SCAFFOLD TAKE → REAPER" }
            else
              div(class: "empty-hint") { "Bind a Work/Take in the session bar above to scaffold markers & stems." }
            end
          end

          # 3. Section-Aware MIDI Co-Writer
          div(class: "pane-section") do
            div(class: "pane-head") do
              span(class: "cyc-label") { "SECTION MIDI CO-WRITER" }
            end
            div(class: "midi-form") do
              div(class: "midi-row") do
                label(class: "cyc-micro") { "PATTERN" }
                select(class: "cyc-select", "data-triptych--production-target": "midiKind") do
                  option(value: "chord_progression") { "CHORD PROGRESSION" }
                  option(value: "arpeggio") { "ARPEGGIO (8TH)" }
                  option(value: "bassline") { "BASSLINE" }
                  option(value: "euclidean_drums") { "EUCLIDEAN DRUMS" }
                end
              end
              if sections.any?
                div(class: "midi-row") do
                  label(class: "cyc-micro") { "SECTION" }
                  select(class: "cyc-select", "data-triptych--production-target": "midiSection") do
                    option(value: "") { "— Use Start Bar —" }
                    sections.each do |s|
                      lbl = s.label.presence || s.kind.to_s.tr("_", " ").capitalize
                      option(value: lbl) { lbl }
                    end
                  end
                end
              end
              div(class: "midi-grid-2") do
                div do
                  label(class: "cyc-micro") { "START BAR" }
                  input(type: "number", value: "1", min: "1", class: "cyc-input", "data-triptych--production-target": "midiStartBar")
                end
                div do
                  label(class: "cyc-micro") { "BARS" }
                  input(type: "number", value: "4", min: "1", max: "32", class: "cyc-input", "data-triptych--production-target": "midiBars")
                end
              end
              div(class: "midi-grid-2") do
                div do
                  label(class: "cyc-micro") { "ROOT" }
                  select(class: "cyc-select", "data-triptych--production-target": "midiRoot") do
                    %w[C C# D Eb E F F# G Ab A Bb B].each { |n| option(value: n) { n } }
                  end
                end
                div do
                  label(class: "cyc-micro") { "SCALE" }
                  select(class: "cyc-select", "data-triptych--production-target": "midiScale") do
                    %w[minor major dorian mixolydian].each { |sc| option(value: sc) { sc.upcase } }
                  end
                end
              end
              div(class: "midi-actions") do
                button(
                  type: "button",
                  class: "cyc-btn is-amber",
                  "data-action": "click->triptych--production#generateMidi"
                ) { "GENERATE MIDI" }
                button(
                  type: "button",
                  class: "cyc-btn",
                  "data-action": "click->triptych--production#captureMidiPattern"
                ) { "CAPTURE PATTERN" }
              end
              div(class: "midi-result", "data-triptych--production-target": "midiResult")
            end
          end

          # 4. Workflows & Batch Replay (Leashed Canary Gate)
          div(class: "pane-section") do
            div(class: "pane-head") do
              span(class: "cyc-label") { "WORKFLOWS & BATCH (#{@workflows.size})" }
              button(
                type: "button",
                class: "cyc-btn",
                "data-action": "click->triptych--production#distillWorkflow"
              ) { "DISTILL SESSION" }
            end
            if @workflows.empty?
              div(class: "empty-hint") { "Apply presets in a session and hit DISTILL SESSION to capture a replayable Vybz::Recipe." }
            else
              div(class: "preset-list") do
                @workflows.each do |wf|
                  steps_n = Array(wf.recipe_hash&.dig("steps")).size
                  div(class: "wf-row") do
                    div(class: "preset-row-top") do
                      span(class: "preset-name") { wf.slug }
                      span(class: class_names("kind-tag", "is-amber" => wf.canary_approved?)) { "CANARY: #{wf.canary_status.upcase}" }
                    end
                    div(class: "preset-row-meta") { "#{steps_n} steps · #{wf.description.to_s.truncate(48)}" }
                    div(class: "wf-actions") do
                      button(
                        type: "button",
                        class: "role-pill",
                        "data-wf-id": wf.id,
                        "data-action": "click->triptych--production#runCanary"
                      ) { "RUN CANARY" }
                      unless wf.canary_approved?
                        button(
                          type: "button",
                          class: "role-pill",
                          "data-wf-id": wf.id,
                          "data-action": "click->triptych--production#approveCanary"
                        ) { "APPROVE" }
                      end
                      if wf.canary_approved?
                        button(
                          type: "button",
                          class: "role-pill active",
                          "data-wf-id": wf.id,
                          "data-action": "click->triptych--production#runBatch"
                        ) { "BATCH REPLAY" }
                      end
                    end
                  end
                end
              end
            end
          end
        end
      end

      def csrf_token_value
        return nil unless respond_to?(:helpers) && helpers.respond_to?(:form_authenticity_token)

        helpers.form_authenticity_token
      rescue StandardError
        nil
      end

      def css
        <<~CSS
          :root {
            --cyc-black: #04040a;
            --cyc-black-2: #080a16;
            --cobalt-deep: #182348;
            --cobalt: #2a3a6f;
            --cobalt-light: #6e87d6;
            --rose-deep: #5b2c46;
            --rose-light: #e08aa5;
            --amber: #ffb45e;
            --cyc-white: #e8f4ff;
            --cyc-white-dim: #9aa7d1;
            --font-display: 'Saira Stencil One', Impact, sans-serif;
            --font-mono: 'IBM Plex Mono', ui-monospace, monospace;
          }
          * { box-sizing: border-box; margin: 0; padding: 0; }
          body {
            background: radial-gradient(ellipse 110% 55% at 50% 0%, #0b1128 0%, var(--cyc-black) 65%);
            color: var(--cyc-white);
            font-family: var(--font-mono);
            font-size: 0.72rem;
            line-height: 1.5;
            min-height: 100vh;
          }
          .tabular { font-variant-numeric: tabular-nums; }
          .hidden { display: none !important; }

          .prod-shell { max-width: 1720px; margin: 0 auto; padding: 14px 18px 24px; display: flex; flex-direction: column; gap: 10px; }

          .horizon-header {
            display: flex; justify-content: space-between; align-items: flex-end; gap: 16px; flex-wrap: wrap;
            padding-bottom: 12px; border-bottom: 1px solid var(--cobalt-deep);
          }
          .studio-title { font-family: var(--font-display); font-size: 1.65rem; letter-spacing: 0.22em; color: var(--cyc-white); line-height: 1.1; }
          .bridge-telemetry { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; font-size: 0.64rem; color: var(--cyc-white-dim); margin-top: 4px; letter-spacing: 0.08em; }
          .bridge-dot { width: 8px; height: 8px; border-radius: 999px; background: var(--rose-light); display: inline-block; }
          .bridge-dot.is-online { background: var(--amber); }
          .telemetry-state { color: var(--cyc-white); font-weight: 600; }
          .sep { color: var(--cobalt); }

          .header-actions { display: flex; align-items: center; gap: 10px; flex-wrap: wrap; }
          .studio-nav { display: flex; gap: 14px; margin-left: 8px; }
          .nav-link { color: var(--cobalt-light); text-decoration: none; font-size: 0.64rem; letter-spacing: 0.14em; }
          .nav-link:hover { color: var(--amber); }

          .session-bar {
            display: flex; justify-content: space-between; align-items: center; gap: 12px; flex-wrap: wrap;
            padding: 8px 12px; background: rgba(8, 10, 22, 0.85); border-bottom: 1px solid var(--cobalt-deep);
          }
          .session-picker, .new-session-form { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }
          .bound-pill { font-size: 0.6rem; padding: 2px 8px; border: 1px solid var(--cobalt); color: var(--cyc-white-dim); letter-spacing: 0.08em; }
          .bound-pill.is-amber { border-color: rgba(255, 180, 94, 0.5); color: var(--amber); }

          .prod-grid {
            display: grid;
            grid-template-columns: 310px minmax(440px, 1fr) 330px;
            gap: 14px;
            align-items: start;
          }
          @media (max-width: 1180px) {
            .prod-grid { grid-template-columns: 1fr; }
          }

          .pane {
            background: rgba(8, 10, 22, 0.72);
            border-top: 1px solid var(--cobalt);
            border-bottom: 1px solid var(--cobalt-deep);
            padding: 12px;
            display: flex;
            flex-direction: column;
            gap: 14px;
          }
          .pane-section { display: flex; flex-direction: column; gap: 8px; padding-bottom: 12px; border-bottom: 1px solid rgba(24, 35, 72, 0.7); }
          .pane-section:last-child { border-bottom: none; padding-bottom: 0; }
          .pane-head { display: flex; justify-content: space-between; align-items: center; gap: 8px; }

          .cyc-label { font-family: var(--font-display); font-size: 0.78rem; letter-spacing: 0.18em; color: var(--cyc-white); }
          .cyc-label-inline { font-size: 0.6rem; letter-spacing: 0.14em; color: var(--cyc-white-dim); }
          .cyc-micro { font-size: 0.58rem; letter-spacing: 0.14em; color: var(--cyc-white-dim); text-transform: uppercase; }
          .target-readout { font-size: 0.58rem; color: var(--amber); letter-spacing: 0.08em; }
          .empty-hint { font-size: 0.65rem; color: var(--cyc-white-dim); padding: 8px 0; }

          .cyc-btn {
            background: transparent; border: 1px solid var(--cobalt); color: var(--cyc-white);
            font-family: var(--font-mono); font-size: 0.62rem; letter-spacing: 0.12em; text-transform: uppercase;
            padding: 6px 10px; cursor: pointer;
          }
          .cyc-btn:hover { border-color: var(--cyc-white); }
          .cyc-btn.is-amber { border-color: var(--amber); color: var(--amber); }
          .cyc-btn.is-amber:hover { background: rgba(255, 180, 94, 0.12); }
          .cyc-btn.is-rose { border-color: var(--rose-light); color: var(--rose-light); }
          .cyc-btn:disabled { opacity: 0.45; cursor: wait; }
          .full-btn { width: 100%; }

          .cyc-input, .cyc-select, .cyc-input-inline, .cyc-select-inline {
            background: var(--cyc-black); border: none; border-bottom: 1px solid var(--cobalt);
            color: var(--cyc-white); font-family: var(--font-mono); font-size: 0.68rem; padding: 5px 6px; width: 100%;
          }
          .cyc-input-inline, .cyc-select-inline { width: auto; min-width: 140px; }
          .cyc-input:focus, .cyc-select:focus, .composer-input:focus { outline: none; border-color: var(--amber); }

          .track-rack { display: flex; flex-direction: column; gap: 4px; max-height: 290px; overflow-y: auto; }
          .track-row {
            padding: 7px 8px; border-left: 2px solid transparent; cursor: pointer;
            background: rgba(4, 4, 10, 0.55); border-bottom: 1px solid rgba(24, 35, 72, 0.5);
          }
          .track-row:hover { border-left-color: var(--cobalt-light); }
          .track-row.is-active { border-left-color: var(--amber); background: rgba(255, 180, 94, 0.06); }
          .track-row-top { display: flex; align-items: baseline; gap: 8px; }
          .track-idx { font-size: 0.6rem; color: var(--cyc-white-dim); }
          .track-name { font-weight: 600; color: var(--cyc-white); flex: 1; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
          .track-meters { font-size: 0.6rem; color: var(--cyc-white-dim); }
          .track-row-sub { margin-top: 4px; }
          .track-flags { display: flex; align-items: center; gap: 4px; flex-wrap: wrap; }
          .flag-chip { font-size: 0.54rem; padding: 0 4px; border: 1px solid var(--cobalt-deep); color: var(--cyc-white-dim); }
          .flag-chip.is-on-rose { border-color: var(--rose-light); color: var(--rose-light); }
          .flag-chip.is-on-amber { border-color: var(--amber); color: var(--amber); }
          .fx-pill { font-size: 0.56rem; padding: 1px 5px; border: 1px solid var(--cobalt); color: var(--cobalt-light); }
          .fx-more, .fx-empty { font-size: 0.56rem; color: var(--cyc-white-dim); }

          .capture-bar { display: flex; flex-direction: column; gap: 6px; padding-top: 8px; border-top: 1px dashed var(--cobalt-deep); }
          .capture-inputs, .capture-actions { display: grid; grid-template-columns: 1fr 110px; gap: 6px; }

          .role-filter-row { display: flex; gap: 4px; flex-wrap: wrap; }
          .role-pill {
            background: transparent; border: 1px solid var(--cobalt-deep); color: var(--cyc-white-dim);
            font-family: var(--font-mono); font-size: 0.56rem; padding: 2px 7px; cursor: pointer;
          }
          .role-pill.active { border-color: var(--amber); color: var(--amber); }

          .preset-list { display: flex; flex-direction: column; gap: 4px; max-height: 260px; overflow-y: auto; }
          .preset-row {
            text-align: left; width: 100%; background: rgba(4, 4, 10, 0.55); border: none;
            border-left: 2px solid var(--cobalt-deep); border-bottom: 1px solid rgba(24, 35, 72, 0.5);
            padding: 7px 8px; cursor: pointer; color: var(--cyc-white); font-family: var(--font-mono);
          }
          .preset-row:hover { border-left-color: var(--cobalt-light); }
          .preset-row.is-active { border-left-color: var(--amber); background: rgba(255, 180, 94, 0.06); }
          .preset-row-top { display: flex; justify-content: space-between; gap: 6px; }
          .preset-name { font-size: 0.68rem; font-weight: 600; }
          .kind-tag { font-size: 0.54rem; color: var(--cobalt-light); }
          .preset-row-meta { display: flex; gap: 6px; margin-top: 3px; font-size: 0.58rem; color: var(--cyc-white-dim); }
          .role-tag { color: var(--amber); }

          .delta-banner {
            padding: 8px 10px; background: rgba(91, 44, 70, 0.22);
            border-left: 2px solid var(--rose-light); border-bottom: 1px solid var(--rose-deep);
          }
          .delta-head { font-size: 0.58rem; letter-spacing: 0.12em; color: var(--rose-light); margin-bottom: 4px; }
          .delta-item { font-size: 0.64rem; color: var(--cyc-white); }

          .turn-stream { display: flex; flex-direction: column; gap: 10px; min-height: 360px; max-height: 540px; overflow-y: auto; padding-right: 4px; }
          .stream-welcome { padding: 18px 14px; border-left: 2px solid var(--cobalt); }
          .welcome-title { font-family: var(--font-display); font-size: 0.9rem; letter-spacing: 0.18em; margin-bottom: 6px; }
          .welcome-copy { font-size: 0.68rem; color: var(--cyc-white-dim); max-width: 68ch; }

          .turn-entry { padding: 9px 10px; border-left: 2px solid var(--cobalt); background: rgba(4, 4, 10, 0.5); }
          .turn-entry.is-user { border-left-color: var(--cobalt-light); }
          .turn-entry.is-assistant { border-left-color: var(--amber); }
          .turn-entry.is-failed { border-left-color: var(--rose-light); }
          .turn-meta { display: flex; gap: 10px; align-items: center; font-size: 0.58rem; color: var(--cyc-white-dim); margin-bottom: 5px; }
          .role-badge { font-weight: 600; color: var(--cobalt-light); letter-spacing: 0.12em; }
          .role-badge.is-amber { color: var(--amber); }
          .undo-tag { color: var(--rose-light); }
          .turn-diff-note { font-size: 0.6rem; color: var(--rose-light); margin-bottom: 5px; }
          .tool-trace { margin: 5px 0; padding: 5px 8px; background: rgba(16, 26, 60, 0.45); border-left: 1px solid var(--cobalt); font-size: 0.6rem; }
          .tool-trace-head { display: flex; justify-content: space-between; color: var(--amber); }
          .tool-trace-body { color: var(--cyc-white-dim); word-break: break-word; margin-top: 2px; }
          .turn-content { font-size: 0.72rem; white-space: pre-wrap; color: var(--cyc-white); max-width: 72ch; }

          .composer-dock { display: flex; flex-direction: column; gap: 8px; padding-top: 10px; border-top: 1px solid var(--cobalt); }
          .quick-chips { display: flex; gap: 6px; flex-wrap: wrap; }
          .chip-btn {
            background: transparent; border: 1px solid var(--cobalt-deep); color: var(--cyc-white-dim);
            font-family: var(--font-mono); font-size: 0.58rem; padding: 3px 8px; cursor: pointer;
          }
          .chip-btn:hover { border-color: var(--amber); color: var(--amber); }
          .composer-row { display: flex; gap: 10px; align-items: stretch; }
          .composer-input {
            flex: 1; background: var(--cyc-black); border: 1px solid var(--cobalt); color: var(--cyc-white);
            font-family: var(--font-mono); font-size: 0.72rem; padding: 8px; resize: vertical;
          }
          .composer-actions { display: flex; flex-direction: column; justify-content: space-between; gap: 6px; min-width: 145px; }
          .sync-toggle { display: flex; align-items: center; gap: 6px; font-size: 0.58rem; color: var(--cyc-white-dim); cursor: pointer; }
          .send-btn { flex: 1; }
          .status-bar { font-size: 0.6rem; color: var(--cyc-white-dim); letter-spacing: 0.06em; }

          .inspector-box { display: flex; flex-direction: column; gap: 8px; max-height: 260px; overflow-y: auto; }
          .fx-block { padding: 6px 0; border-bottom: 1px dashed var(--cobalt-deep); }
          .fx-block-title { font-size: 0.66rem; font-weight: 600; color: var(--amber); margin-bottom: 4px; }
          .param-row { display: grid; grid-template-columns: 1fr 64px 70px; gap: 6px; align-items: center; font-size: 0.6rem; margin-top: 3px; }
          .param-name { color: var(--cyc-white-dim); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
          .param-fmt { color: var(--cyc-white); text-align: right; }
          .deploy-actions { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; }

          .take-meta { font-size: 0.66rem; color: var(--cyc-white); }
          .take-sub { font-size: 0.6rem; color: var(--cyc-white-dim); margin-top: 2px; }

          .midi-form { display: flex; flex-direction: column; gap: 8px; }
          .midi-row { display: flex; flex-direction: column; gap: 3px; }
          .midi-grid-2 { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; }
          .midi-actions { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; margin-top: 4px; }
          .midi-result { font-size: 0.62rem; color: var(--amber); }

          .wf-row { padding: 7px 8px; background: rgba(4, 4, 10, 0.55); border-left: 2px solid var(--cobalt); border-bottom: 1px solid rgba(24, 35, 72, 0.5); }
          .wf-actions { display: flex; gap: 6px; margin-top: 5px; flex-wrap: wrap; }
          .kind-tag.is-amber { color: var(--amber); }

          .controls-drawer { padding: 8px; border: 1px solid var(--cobalt-deep); background: rgba(4, 4, 10, 0.75); }
        CSS
      end
    end
  end
end
