# frozen_string_literal: true

module Triptych
  module Views
    class LyricsStudio < Triptych::ApplicationComponent
      def initialize(works:, work:, versions:, document:, controls:, presets:)
        @works = works
        @work = work
        @versions = versions
        @document = document
        @controls = controls
        @presets = presets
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
        title { "Triptych — Lyric Studio#{@document ? " · #{@document.title}" : ''}" }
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
          class: "lyric-studio",
          "data-controller": "triptych--lyric-studio",
          "data-triptych--lyric-studio-doc-id-value": @document&.id.to_s,
          "data-triptych--lyric-studio-links-value": (@document ? serialize_links_map.to_json : "{}")
        ) do
          render_header
          render_work_and_version_bar
          if @document
            div(class: "workspace-grid") do
              render_structure_pane
              render_center_editor_pane
              render_assist_and_controls_pane
            end
          else
            render_empty_state
          end
        end
      end

      def render_header
        div(class: "studio-header") do
          div do
            div(class: "studio-title") { "LYRIC STUDIO" }
            div(class: "studio-subtitle") { "Section · Line · Word Prosody · Canonical / Alt / Ext Versioning" }
          end
          div(class: "studio-nav") do
            a(href: "/trip", class: "nav-link") { "SPREAD" }
            a(href: "/trip/catalog", class: "nav-link") { "CATALOG" }
            a(href: "/trip/prompts", class: "nav-link") { "PROMPT STUDIO" }
            a(href: "/trip/production", class: "nav-link") { "PRODUCTION" }
            a(href: "/trip/narrative", class: "nav-link") { "NARRATIVE" }
          end
        end
      end

      def render_work_and_version_bar
        div(class: "version-bar") do
          div(class: "work-picker") do
            span(class: "cyc-label-inline") { "WORK:" }
            select(class: "cyc-select-inline", "data-action": "change->triptych--lyric-studio#navigate") do
              option(value: "/trip/lyrics", selected: @work.nil?) { "— Scratchpad (Unbound) —" }
              @works.each do |w|
                option(value: "/trip/works/#{w.id}/lyrics", selected: @work&.id == w.id) { w.title }
              end
            end
          end

          div(class: "version-tabs") do
            @versions.each do |ver|
              badge_class = "ver-badge is-#{ver.version_kind}"
              a(
                href: "/trip/lyrics/#{ver.id}",
                class: class_names("ver-tab", "active" => ver.id == @document&.id)
              ) do
                span(class: badge_class) { ver.version_kind.upcase }
                span { ver.title }
              end
            end
          end

          form(action: "/trip/lyrics", method: "post", class: "new-doc-form") do
            input(type: "hidden", name: "authenticity_token", value: helpers.form_authenticity_token) if respond_to?(:helpers) && helpers.respond_to?(:form_authenticity_token)
            input(type: "hidden", name: "work_id", value: @work&.id.to_s)
            input(type: "hidden", name: "version_kind", value: @versions.empty? ? "canonical" : "draft")
            button(type: "submit", class: "cyc-btn") { @versions.empty? ? "+ NEW CANONICAL LYRIC" : "+ NEW DRAFT" }
          end
        end
      end

      def render_empty_state
        div(class: "empty-box") do
          p { "No lyric document exists for #{@work ? "'#{@work.title}'" : 'scratchpad'} yet." }
          p(style: "margin-top: 8px; color: var(--cyc-white-dim);") { "Click '+ NEW CANONICAL LYRIC' above to create the canonical version." }
        end
      end

      def render_structure_pane
        div(class: "pane") do
          div(class: "cyc-label") { "SECTIONS (#{@document.sections.size})" }
          div(class: "section-outline") do
            @document.sections.each do |sec|
              div(class: class_names("outline-item", "is-ext" => sec.is_extended_addition)) do
                div(class: "outline-head") do
                  span(class: "sec-kind-tag") { sec.section_kind.upcase }
                  span(class: "sec-name") { sec.label }
                end
                div(class: "outline-meta") do
                  plain "#{sec.lines.size} lines · #{sec.total_syllables} syl"
                  span(class: "ext-flag") { " · EXT" } if sec.is_extended_addition
                end
              end
            end
          end

          div(class: "cyc-label", style: "margin-top: 18px") { "VERSION OPERATIONS" }
          div(class: "ver-ops") do
            unless @document.canonical?
              button(
                type: "button",
                class: "cyc-btn full-w",
                "data-action": "click->triptych--lyric-studio#promoteCanonical"
              ) { "PROMOTE TO CANONICAL" }
            end

            div(class: "fork-group") do
              select(class: "cyc-ctrl-select", "data-triptych--lyric-studio-target": "altAlignment") do
                option(value: "fem_to_masc") { "Alt: Gender Align (she/her → he/him)" }
                option(value: "masc_to_fem") { "Alt: Gender Align (he/him → she/her)" }
                option(value: "to_neutral")  { "Alt: Gender Align (→ they/them)" }
                option(value: "swap")        { "Alt: Swap All Gendered Roles" }
              end
              button(
                type: "button",
                class: "cyc-pill full-w",
                "data-action": "click->triptych--lyric-studio#forkAlt"
              ) { "FORK → ALT VERSION" }
            end

            div(class: "fork-group") do
              input(
                type: "text",
                class: "slot-input",
                value: "Verse 3, Bridge (Extended), Outro Coda",
                "data-triptych--lyric-studio-target": "extSections"
              )
              button(
                type: "button",
                class: "cyc-pill full-w",
                "data-action": "click->triptych--lyric-studio#forkExt"
              ) { "FORK → EXTENDED ('EXT')" }
            end
          end

          if Array(@document.theme_tags).any?
            div(class: "cyc-label", style: "margin-top: 16px") { "THEME TAGS (→ WORK)" }
            div(class: "tag-cloud") do
              Array(@document.theme_tags).each do |tag|
                span(class: "theme-tag") { tag }
              end
            end
          end
        end
      end

      def render_center_editor_pane
        div(class: "pane center-pane") do
          div(class: "editor-toolbar") do
            div(class: "doc-meta-inputs") do
              input(
                type: "text",
                class: "title-input",
                value: @document.title,
                "data-triptych--lyric-studio-target": "titleInput"
              )
              span(class: "ver-badge is-#{@document.version_kind}") { @document.version_kind.upcase }
            end

            div(class: "mode-buttons") do
              button(
                type: "button",
                class: "cyc-pill active",
                "data-mode": "revision",
                "data-triptych--lyric-studio-target": "modeBtn",
                "data-action": "click->triptych--lyric-studio#setMode"
              ) { "REVISION / PROSODY" }
              button(
                type: "button",
                class: "cyc-pill",
                "data-mode": "writing",
                "data-triptych--lyric-studio-target": "modeBtn",
                "data-action": "click->triptych--lyric-studio#setMode"
              ) { "WRITING EDITOR" }
              button(
                type: "button",
                class: "cyc-btn",
                "data-action": "click->triptych--lyric-studio#saveDocument"
              ) { "SAVE & PARSE" }
            end
          end

          if @document.summary.present?
            div(class: "doc-summary") { @document.summary }
          end

          # Writing Mode (raw bracketed markdown)
          div(class: "writing-pane hidden", "data-triptych--lyric-studio-target": "writingPane") do
            textarea(
              class: "lyric-textarea",
              rows: 22,
              "data-triptych--lyric-studio-target": "markdownInput"
            ) { @document.to_markdown }
          end

          # Revision Mode (Section -> Line -> Word interactive token view)
          div(class: "revision-pane", "data-triptych--lyric-studio-target": "revisionPane") do
            div(class: "legend-strip") do
              span(class: "leg-item is-rhyme") { "● End/Internal Rhyme" }
              span(class: "leg-item is-motif") { "● Recurring Motif" }
              span(class: "leg-item is-gender") { "● Gender-Aligned Token" }
              span(class: "leg-hint") { "Click any word to inspect links & cascade impact" }
            end

            @document.sections.each do |sec|
              div(class: class_names("sec-card", "is-ext" => sec.is_extended_addition)) do
                div(class: "sec-card-header") do
                  span(class: "sec-card-title") { "[#{sec.label}]" }
                  span(class: "sec-card-stats") { "#{sec.section_kind} · #{sec.lines.size} lines · #{sec.total_syllables} syllables" }
                end
                div(class: "sec-lines") do
                  sec.lines.each do |ln|
                    div(class: "line-row", "data-line-id": ln.id) do
                      span(class: "line-num") { (ln.seq + 1).to_s.rjust(2, "0") }
                      div(class: "line-words") do
                        ln.words.each do |w|
                          has_rhyme = word_has_link?(w.id, "rhyme")
                          has_motif = word_has_link?(w.id, "motif")
                          span(
                            class: class_names(
                              "word-chip",
                              "has-rhyme" => has_rhyme,
                              "has-motif" => has_motif,
                              "has-gender" => w.gendered?
                            ),
                            "data-word-id": w.id,
                            "data-word-surface": w.surface,
                            "data-word-syllables": w.syllables,
                            "data-word-gender": w.gender_role.to_s,
                            "data-triptych--lyric-studio-target": "wordChip",
                            "data-action": "click->triptych--lyric-studio#inspectWord"
                          ) { w.surface }
                        end
                      end
                      div(class: "line-badges") do
                        span(class: "syl-badge", title: ln.stress_pattern.to_s) { "#{ln.syllable_count}s" }
                        if ln.rhyme_key.present?
                          span(class: "rhyme-badge") { ln.rhyme_key }
                        end
                      end
                    end
                  end
                end
              end
            end
          end

          div(class: "stats-footer", "data-triptych--lyric-studio-target": "statusLine") do
            plain "#{@document.section_count} sections · #{@document.line_count} lines · #{@document.word_count} words · #{@document.links.size} links · 0 per-word LLM calls"
          end
        end
      end

      def render_assist_and_controls_pane
        div(class: "right-col") do
          div(class: "pane", style: "margin-bottom: 14px") do
            div(class: "cyc-label") { "BATCHED AI CO-WRITER (1 CALL / PASS)" }
            div(class: "ai-actions") do
              button(
                type: "button",
                class: "cyc-btn full-w",
                "data-action": "click->triptych--lyric-studio#runAnalyze"
              ) { "ANALYZE METER, LINKS & THEMES" }

              textarea(
                class: "goal-input",
                rows: 2,
                placeholder: "Revision goal (e.g. 'Fill [___] blanks and tighten Chorus to 8 syllables/line')…",
                "data-triptych--lyric-studio-target": "revisionGoal"
              )
              button(
                type: "button",
                class: "cyc-pill full-w",
                "data-action": "click->triptych--lyric-studio#runRevise"
              ) { "SUGGEST BATCH REVISIONS" }
            end
            div(class: "ai-results", "data-triptych--lyric-studio-target": "aiResults")
          end

          div(class: "pane", style: "margin-bottom: 14px") do
            div(class: "cyc-label") { "LINKED ENTITIES & CASCADE IMPACT" }
            div(class: "cascade-box", "data-triptych--lyric-studio-target": "cascadeBox") do
              plain "Select a highlighted word in Revision Mode to inspect its rhyme, motif, and gender-alignment links."
            end
          end

          render Triptych::Panel::PromptDrawer.new(
            controls: @controls,
            presets: @presets,
            active_values: @document.active_controls || {},
            stimulus_controller: "triptych--lyric-studio",
            compact: true
          )
        end
      end

      def word_has_link?(word_id, substring)
        @link_kinds_by_node ||= begin
          map = Hash.new { |h, k| h[k] = [] }
          @document.links.each do |lk|
            map[lk.src_id] << lk.kind
            map[lk.dst_id] << lk.kind
          end
          map
        end
        @link_kinds_by_node[word_id].any? { |k| k.include?(substring) }
      end

      def serialize_links_map
        map = Hash.new { |h, k| h[k] = [] }
        @document.links.each do |lk|
          entry = { id: lk.id, kind: lk.kind, src_id: lk.src_id, dst_id: lk.dst_id, label: lk.label, note: lk.note, cascade_warning: lk.cascade_warning }
          map[lk.src_id] << entry
          map[lk.dst_id] << entry
        end
        map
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
            --mint: #6fe3b2;
            --cyc-white: #e8f4ff;
            --cyc-white-dim: rgba(232, 244, 255, 0.48);
            --font-display: 'Saira Stencil One', Impact, sans-serif;
            --font-mono: 'IBM Plex Mono', ui-monospace, monospace;
          }
          * { margin: 0; padding: 0; box-sizing: border-box; }
          body { font-family: var(--font-mono); background: var(--cyc-black); color: var(--cyc-white); font-size: 0.72rem; line-height: 1.5; min-height: 100vh; }
          .hidden { display: none !important; }
          .lyric-studio { padding: 20px 28px; max-width: 1640px; margin: 0 auto; }
          .studio-header { display: flex; justify-content: space-between; align-items: baseline; border-bottom: 1px solid var(--cobalt-deep); padding-bottom: 14px; margin-bottom: 14px; }
          .studio-title { font-family: var(--font-display); font-size: 1.7rem; letter-spacing: 0.22em; }
          .studio-subtitle { font-size: 0.62rem; letter-spacing: 0.14em; text-transform: uppercase; color: var(--cyc-white-dim); margin-top: 3px; }
          .studio-nav { display: flex; gap: 16px; }
          .nav-link { color: var(--cobalt-light); text-decoration: none; letter-spacing: 0.12em; font-size: 0.65rem; }
          .nav-link:hover { color: var(--amber); }

          .version-bar { display: flex; flex-wrap: wrap; gap: 12px; align-items: center; justify-content: space-between; background: var(--cyc-black-2); border: 1px solid var(--cobalt-deep); padding: 10px 14px; margin-bottom: 16px; }
          .work-picker { display: flex; align-items: center; gap: 8px; }
          .cyc-label-inline { font-size: 0.62rem; letter-spacing: 0.12em; color: var(--cyc-white-dim); }
          .cyc-select-inline { background: var(--cyc-black); border: 1px solid var(--cobalt-deep); color: var(--cyc-white); font-family: var(--font-mono); font-size: 0.7rem; padding: 5px 8px; }
          .version-tabs { display: flex; flex-wrap: wrap; gap: 6px; flex: 1; }
          .ver-tab { display: inline-flex; align-items: center; gap: 6px; padding: 5px 10px; border: 1px solid var(--cobalt-deep); color: var(--cyc-white-dim); text-decoration: none; font-size: 0.66rem; }
          .ver-tab.active { border-color: var(--amber); color: var(--cyc-white); background: rgba(255, 180, 94, 0.06); }
          .ver-badge { font-size: 0.56rem; padding: 1px 5px; letter-spacing: 0.1em; border: 1px solid currentColor; }
          .ver-badge.is-canonical { color: var(--amber); }
          .ver-badge.is-alt { color: var(--rose-light); }
          .ver-badge.is-ext { color: var(--mint); }
          .ver-badge.is-draft { color: var(--cobalt-light); }

          .workspace-grid { display: grid; grid-template-columns: 270px 1fr 330px; gap: 16px; align-items: start; }
          .pane, .cyc-prompt-drawer { background: var(--cyc-black-2); border: 1px solid var(--cobalt-deep); padding: 14px; }
          .cyc-label { font-size: 0.62rem; letter-spacing: 0.14em; text-transform: uppercase; color: var(--cyc-white-dim); margin-bottom: 10px; }
          .cyc-pill, .cyc-btn {
            background: transparent; border: 1px solid var(--cobalt-deep); color: var(--cyc-white-dim);
            font-family: var(--font-mono); font-size: 0.64rem; letter-spacing: 0.1em; text-transform: uppercase;
            padding: 6px 10px; cursor: pointer;
          }
          .cyc-pill:hover, .cyc-btn:hover { border-color: var(--cobalt-light); color: var(--cyc-white); }
          .cyc-pill.active, .cyc-btn { border-color: var(--amber); color: var(--amber); }
          .full-w { width: 100%; text-align: center; margin-top: 6px; }

          .outline-item { padding: 7px 8px; border-left: 2px solid var(--cobalt); margin-bottom: 6px; background: rgba(16, 26, 60, 0.25); }
          .outline-item.is-ext { border-left-color: var(--mint); }
          .outline-head { display: flex; gap: 6px; align-items: center; }
          .sec-kind-tag { font-size: 0.55rem; color: var(--amber); letter-spacing: 0.08em; }
          .outline-meta { font-size: 0.6rem; color: var(--cyc-white-dim); margin-top: 2px; }
          .ext-flag { color: var(--mint); }
          .fork-group { margin-top: 10px; padding-top: 10px; border-top: 1px solid rgba(42, 58, 111, 0.35); }
          .tag-cloud { display: flex; flex-wrap: wrap; gap: 5px; }
          .theme-tag { font-size: 0.6rem; padding: 2px 6px; border: 1px solid var(--cobalt); color: var(--cyc-white-dim); }

          .editor-toolbar { display: flex; justify-content: space-between; align-items: center; gap: 12px; margin-bottom: 12px; flex-wrap: wrap; }
          .doc-meta-inputs { display: flex; align-items: center; gap: 8px; flex: 1; }
          .title-input { background: var(--cyc-black); border: 1px solid var(--cobalt-deep); color: var(--cyc-white); font-family: var(--font-mono); font-size: 0.82rem; padding: 6px 10px; min-width: 260px; flex: 1; }
          .mode-buttons { display: flex; gap: 6px; }
          .doc-summary { font-size: 0.65rem; color: var(--rose-light); margin-bottom: 12px; padding: 6px 10px; border-left: 2px solid var(--rose-light); background: rgba(224, 138, 165, 0.06); }
          .lyric-textarea, .goal-input, .cyc-ctrl-select, .slot-input {
            width: 100%; background: var(--cyc-black); border: 1px solid var(--cobalt-deep);
            color: var(--cyc-white); font-family: var(--font-mono); font-size: 0.74rem; padding: 10px; line-height: 1.65;
          }
          .legend-strip { display: flex; gap: 14px; flex-wrap: wrap; font-size: 0.6rem; padding-bottom: 10px; margin-bottom: 12px; border-bottom: 1px solid var(--cobalt-deep); color: var(--cyc-white-dim); }
          .leg-item.is-rhyme { color: var(--amber); }
          .leg-item.is-motif { color: var(--mint); }
          .leg-item.is-gender { color: var(--rose-light); }

          .sec-card { border: 1px solid var(--cobalt-deep); background: var(--cyc-black); padding: 12px; margin-bottom: 12px; }
          .sec-card.is-ext { border-color: rgba(111, 227, 178, 0.45); }
          .sec-card-header { display: flex; justify-content: space-between; margin-bottom: 8px; padding-bottom: 6px; border-bottom: 1px dashed rgba(61, 82, 144, 0.4); }
          .sec-card-title { color: var(--amber); font-weight: 600; letter-spacing: 0.08em; }
          .sec-card-stats { font-size: 0.6rem; color: var(--cyc-white-dim); }
          .line-row { display: grid; grid-template-columns: 24px 1fr auto; gap: 8px; align-items: baseline; padding: 4px 0; }
          .line-num { font-size: 0.58rem; color: var(--cyc-white-dim); }
          .line-words { display: flex; flex-wrap: wrap; gap: 4px; }
          .word-chip { padding: 1px 4px; cursor: pointer; border-bottom: 1px solid transparent; transition: all 140ms ease; }
          .word-chip:hover { background: rgba(61, 82, 144, 0.28); }
          .word-chip.has-rhyme { border-bottom-color: var(--amber); color: #ffe3bf; }
          .word-chip.has-motif { background: rgba(111, 227, 178, 0.1); }
          .word-chip.has-gender { border: 1px dashed var(--rose-light); color: var(--rose-light); }
          .word-chip.is-linked-peer { outline: 1px solid var(--amber); background: rgba(255, 180, 94, 0.22); }
          .line-badges { display: flex; gap: 5px; align-items: center; }
          .syl-badge { font-size: 0.58rem; color: var(--cyc-white-dim); padding: 1px 5px; background: var(--cyc-black-2); border: 1px solid var(--cobalt-deep); }
          .rhyme-badge { font-size: 0.58rem; color: var(--amber); padding: 1px 5px; border: 1px solid rgba(255, 180, 94, 0.5); }
          .stats-footer { margin-top: 10px; font-size: 0.62rem; color: var(--cyc-white-dim); }

          .cascade-box, .ai-results { font-size: 0.65rem; color: var(--cyc-white-dim); line-height: 1.5; max-height: 220px; overflow-y: auto; margin-top: 8px; }
          .cyc-preset-pills { display: flex; flex-wrap: wrap; gap: 5px; margin-bottom: 10px; }
          .cyc-controls-list { display: flex; flex-direction: column; gap: 10px; }
          .cyc-ctrl-head { display: flex; justify-content: space-between; font-size: 0.64rem; }
          .cyc-ctrl-val { color: var(--amber); }
          .cyc-ctrl-slider { width: 100%; accent-color: var(--amber); }
          .empty-box { padding: 48px; text-align: center; border: 1px dashed var(--cobalt); background: var(--cyc-black-2); }
          @media (max-width: 1200px) { .workspace-grid { grid-template-columns: 1fr; } }
        CSS
      end
    end
  end
end
