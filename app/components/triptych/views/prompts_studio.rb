# frozen_string_literal: true

module Triptych
  module Views
    class PromptsStudio < Triptych::ApplicationComponent
      def initialize(domain:, domains:, controls:, presets:, templates:, active_template:, compiled_preview:)
        @domain = domain
        @domains = domains
        @controls = controls
        @presets = presets
        @templates = templates
        @active_template = active_template
        @compiled_preview = compiled_preview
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
        title { "Triptych — Prompt Studio" }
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
        div(
          class: "prompt-studio",
          "data-controller": "triptych--prompt-studio",
          "data-triptych--prompt-studio-compile-url-value": "/trip/prompts/compile",
          "data-triptych--prompt-studio-presets-url-value": "/trip/prompts/presets",
          "data-triptych--prompt-studio-domain-value": @domain
        ) do
          render_header
          render_domain_tabs
          div(class: "studio-grid") do
            render_composer_pane
            render Triptych::Panel::PromptDrawer.new(
              controls: @controls,
              presets: @presets,
              active_values: @active_template.respond_to?(:active_controls) ? (@active_template.active_controls || {}) : (@active_template&.dig(:active_controls) || {}),
              stimulus_controller: "triptych--prompt-studio"
            )
            render_output_pane
          end
        end
      end

      def render_header
        div(class: "studio-header") do
          div do
            div(class: "studio-title") { "PROMPT STUDIO" }
            div(class: "studio-subtitle") { "Declarative dials · template slots · keeper skill memory" }
          end
          div(class: "studio-nav") do
            a(href: "/trip", class: "nav-link") { "SPREAD" }
            a(href: "/trip/catalog", class: "nav-link") { "CATALOG" }
            a(href: "/trip/lyrics", class: "nav-link") { "LYRIC STUDIO" }
            a(href: "/trip/production", class: "nav-link") { "PRODUCTION" }
            a(href: "/trip/narrative", class: "nav-link") { "NARRATIVE" }
          end
        end
      end

      def render_domain_tabs
        div(class: "domain-bar") do
          @domains.each do |dom|
            a(
              href: "/trip/prompts?domain=#{dom}",
              class: class_names("cyc-pill", "active" => dom == @domain)
            ) { dom.tr("_", " ").upcase }
          end
        end
      end

      def render_composer_pane
        div(class: "pane") do
          div(class: "cyc-label") { "BASE TEMPLATE & SLOTS" }
          if @templates.any?
            select(
              class: "cyc-ctrl-select",
              "data-action": "change->triptych--prompt-studio#selectTemplate"
            ) do
              @templates.each do |tpl|
                name = tpl.respond_to?(:name) ? tpl.name : tpl[:name]
                body = tpl.respond_to?(:content) ? tpl.content : tpl[:body]
                slots = tpl.respond_to?(:slots) ? tpl.slots : tpl[:slots]
                ctrls = tpl.respond_to?(:active_controls) ? tpl.active_controls : tpl[:active_controls]
                option(
                  value: name,
                  selected: (@active_template && name == (@active_template.respond_to?(:name) ? @active_template.name : @active_template[:name])),
                  "data-body": body,
                  "data-slots": Array(slots).to_json,
                  "data-controls": (ctrls || {}).to_json
                ) { name }
              end
            end
          end

          textarea(
            class: "base-editor",
            rows: 7,
            "data-triptych--prompt-studio-target": "basePrompt",
            "data-action": "input->triptych--prompt-studio#scheduleCompile"
          ) { @active_template ? (@active_template.respond_to?(:content) ? @active_template.content : @active_template[:body]) : "" }

          div(class: "cyc-label", style: "margin-top: 16px") { "TEMPLATE SLOTS ({{slot}})" }
          div(class: "slots-box", "data-triptych--prompt-studio-target": "slotsContainer") do
            slots = @active_template ? (@active_template.respond_to?(:slots) ? @active_template.slots : @active_template[:slots]) : []
            Array(slots).each do |slot_name|
              div(class: "slot-row") do
                label(class: "slot-name") { "{{#{slot_name}}}" }
                input(
                  type: "text",
                  class: "slot-input",
                  placeholder: "value for #{slot_name}",
                  "data-slot-key": slot_name,
                  "data-triptych--prompt-studio-target": "slotInput",
                  "data-action": "input->triptych--prompt-studio#scheduleCompile"
                )
              end
            end
          end

          div(class: "preset-save-bar") do
            input(
              type: "text",
              class: "slot-input",
              placeholder: "New preset name…",
              "data-triptych--prompt-studio-target": "presetName"
            )
            button(
              type: "button",
              class: "cyc-btn",
              "data-action": "click->triptych--prompt-studio#savePreset"
            ) { "SAVE PRESET" }
          end
        end
      end

      def render_output_pane
        div(class: "pane") do
          div(class: "output-head") do
            span(class: "cyc-label") { "COMPILED PROMPT" }
            button(
              type: "button",
              class: "cyc-pill",
              "data-action": "click->triptych--prompt-studio#copyCompiled"
            ) { "COPY" }
          end
          pre(class: "compiled-box", "data-triptych--prompt-studio-target": "compiledOutput") { @compiled_preview }
          div(class: "status-line", "data-triptych--prompt-studio-target": "statusLine") { "Ready" }
        end
      end

      def css
        <<~CSS
          :root {
            --cyc-black: #04040a;
            --cyc-black-2: #060714;
            --cobalt-deep: #101a3c;
            --cobalt: #2a3a6f;
            --cobalt-light: #3d5290;
            --rose-light: #e08aa5;
            --amber: #ffb45e;
            --cyc-white: #e8f4ff;
            --cyc-white-dim: rgba(232, 244, 255, 0.48);
            --font-display: 'Saira Stencil One', Impact, sans-serif;
            --font-mono: 'IBM Plex Mono', ui-monospace, monospace;
          }
          * { margin: 0; padding: 0; box-sizing: border-box; }
          body { font-family: var(--font-mono); background: var(--cyc-black); color: var(--cyc-white); font-size: 0.72rem; line-height: 1.5; min-height: 100vh; }
          .prompt-studio { padding: 24px 32px; max-width: 1520px; margin: 0 auto; }
          .studio-header { display: flex; justify-content: space-between; align-items: baseline; border-bottom: 1px solid var(--cobalt-deep); padding-bottom: 16px; margin-bottom: 16px; }
          .studio-title { font-family: var(--font-display); font-size: 1.75rem; letter-spacing: 0.22em; }
          .studio-subtitle { font-size: 0.625rem; letter-spacing: 0.14em; text-transform: uppercase; color: var(--cyc-white-dim); margin-top: 4px; }
          .studio-nav { display: flex; gap: 16px; }
          .nav-link { color: var(--cobalt-light); text-decoration: none; letter-spacing: 0.12em; font-size: 0.65rem; }
          .nav-link:hover { color: var(--amber); }
          .domain-bar { display: flex; gap: 8px; flex-wrap: wrap; margin-bottom: 20px; }
          .studio-grid { display: grid; grid-template-columns: 1.1fr 1fr 1.2fr; gap: 16px; align-items: start; }
          .pane, .cyc-prompt-drawer { background: var(--cyc-black-2); border: 1px solid var(--cobalt-deep); padding: 16px; }
          .cyc-label { font-size: 0.625rem; letter-spacing: 0.14em; text-transform: uppercase; color: var(--cyc-white-dim); margin-bottom: 10px; }
          .cyc-pill, .cyc-btn {
            background: transparent; border: 1px solid var(--cobalt-deep); color: var(--cyc-white-dim);
            font-family: var(--font-mono); font-size: 0.65rem; letter-spacing: 0.1em; text-transform: uppercase;
            padding: 6px 10px; cursor: pointer; text-decoration: none; display: inline-block;
          }
          .cyc-pill:hover, .cyc-btn:hover { border-color: var(--cobalt-light); color: var(--cyc-white); }
          .cyc-pill.active, .cyc-btn { border-color: var(--amber); color: var(--amber); }
          .cyc-preset-pills { display: flex; flex-wrap: wrap; gap: 6px; margin-bottom: 14px; }
          .cyc-controls-list { display: flex; flex-direction: column; gap: 12px; max-height: 68vh; overflow-y: auto; padding-right: 4px; }
          .cyc-ctrl-row { border-top: 1px solid rgba(42, 58, 111, 0.35); padding-top: 10px; }
          .cyc-ctrl-head { display: flex; justify-content: space-between; margin-bottom: 4px; }
          .cyc-ctrl-name { color: var(--cyc-white); font-weight: 600; }
          .cyc-ctrl-val { color: var(--amber); }
          .cyc-ctrl-desc { font-size: 0.625rem; color: var(--cyc-white-dim); margin-bottom: 6px; }
          .cyc-ctrl-slider { width: 100%; accent-color: var(--amber); }
          .cyc-ctrl-select, .slot-input, .base-editor {
            width: 100%; background: var(--cyc-black); border: 1px solid var(--cobalt-deep);
            color: var(--cyc-white); font-family: var(--font-mono); font-size: 0.7rem; padding: 8px;
          }
          .base-editor { margin-top: 10px; resize: vertical; line-height: 1.5; }
          .slot-row { display: grid; grid-template-columns: 140px 1fr; gap: 8px; align-items: center; margin-bottom: 8px; }
          .slot-name { color: var(--rose-light); font-size: 0.65rem; }
          .preset-save-bar { display: flex; gap: 8px; margin-top: 16px; }
          .output-head { display: flex; justify-content: space-between; align-items: center; margin-bottom: 10px; }
          .compiled-box {
            background: var(--cyc-black); border: 1px solid var(--cobalt-deep); padding: 12px;
            white-space: pre-wrap; word-break: break-word; min-height: 360px; max-height: 68vh; overflow-y: auto;
            color: var(--cyc-white); font-size: 0.68rem;
          }
          .status-line { margin-top: 8px; font-size: 0.625rem; color: var(--cyc-white-dim); }
          @media (max-width: 1100px) { .studio-grid { grid-template-columns: 1fr; } }
        CSS
      end
    end
  end
end
