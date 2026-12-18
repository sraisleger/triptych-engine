module Triptych
  module Views
    # /trip/audio_editor — non-destructive audio workbench. Sources (uploads and
    # library tracks) and clips on the left; a zoomable waveform with draggable
    # markers in the middle; a drag-and-drop sequencer along the bottom that
    # renders NEW files through ffmpeg background jobs. Interaction lives in
    # triptych/controllers/audio_editor_controller.js.
    class AudioEditor < Triptych::ApplicationComponent
      def initialize(state:, token:)
        @state = state
        @token = token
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
        title { "Triptych — Audio Editor" }
        meta(name: "viewport", content: "width=device-width, initial-scale=1")
        link(rel: "preconnect", href: "https://fonts.googleapis.com")
        link(rel: "preconnect", href: "https://fonts.gstatic.com", crossorigin: true)
        link(rel: "stylesheet", href: "https://fonts.googleapis.com/css2?family=Saira+Stencil+One&family=IBM+Plex+Mono:wght@400;500;600&display=swap")
        style { raw(Phlex::SGML::SafeValue.new(css)) }
        javascript_importmap_tags
      end

      def render_body
        div(class: "ae", data_controller: "triptych--audio-editor",
            data_triptych__audio_editor_token_value: @token,
            data_triptych__audio_editor_state_value: @state.to_json) do
          header(class: "topbar") do
            h1 { "Audio Editor" }
            nav do
              a(href: "/trip") { "Spread" }
              a(href: "/trip/playlists") { "Playlists" }
              a(href: "/trip/radio/breaks") { "Breaks" }
              a(href: "/trip/catalog") { "Catalog" }
              a(href: "/trip/lab") { "Lab" }
            end
          end
          div(class: "flash", role: "status", aria_live: "polite", data_triptych__audio_editor_target: "flash", hidden: true)

          div(class: "workbench") do
            render_library
            render_editor
          end
          render_sequencer
        end
      end

      def render_library
        aside(class: "rail") do
          section(class: "rail-sec") do
            h2 { "Sources" }
            label(class: "drop", data_triptych__audio_editor_target: "dropzone",
                  data_action: "dragover->triptych--audio-editor#uploadDragOver dragleave->triptych--audio-editor#uploadDragLeave drop->triptych--audio-editor#uploadDrop") do
              span { "Drop audio here or " }
              span(class: "link") { "choose files" }
              input(type: "file", multiple: true, accept: "audio/*,.mp3,.wav,.flac,.ogg,.m4a,.aac,.aif,.aiff,.opus", class: "sr-only",
                    data_action: "change->triptych--audio-editor#uploadPicked")
            end
            div(class: "lib-search") do
              input(type: "search", class: "f-input", placeholder: "add from library…", aria_label: "Search library tracks",
                    data_triptych__audio_editor_target: "libQuery", data_action: "input->triptych--audio-editor#searchLibrary")
            end
            ul(class: "lib-results", data_triptych__audio_editor_target: "libResults")
            ul(class: "list", data_triptych__audio_editor_target: "sources")
          end
          section(class: "rail-sec") do
            h2 do
              plain "Clips"
              span(class: "hint") { "drag to sequence" }
            end
            ul(class: "list", data_triptych__audio_editor_target: "clips")
          end
        end
      end

      def render_editor
        main(class: "editor") do
          div(class: "ed-head") do
            div(class: "ed-title") do
              input(type: "text", class: "name-input", aria_label: "Source name", disabled: true,
                    data_triptych__audio_editor_target: "sourceName", data_action: "change->triptych--audio-editor#renameSource")
              span(class: "meta", data_triptych__audio_editor_target: "sourceMeta")
            end
            div(class: "readout") do
              span(class: "time", data_triptych__audio_editor_target: "clock") { "00:00.000" }
              span(class: "sel", data_triptych__audio_editor_target: "selReadout")
            end
          end

          div(class: "empty-wave", data_triptych__audio_editor_target: "waveEmpty") do
            plain "Select or upload a source to see its waveform."
          end
          div(class: "wave-wrap", hidden: true, data_triptych__audio_editor_target: "waveArea") do
            canvas(class: "overview", height: 44, aria_label: "Waveform overview — drag to move the view",
                   data_triptych__audio_editor_target: "overview")
            div(class: "wave-box", data_triptych__audio_editor_target: "waveBox") do
              canvas(class: "wave", tabindex: 0, aria_label: "Waveform. Space plays, M drops a marker, arrows nudge the selected marker.",
                     data_triptych__audio_editor_target: "wave")
            end
          end

          div(class: "toolbar", role: "toolbar", aria_label: "Waveform tools") do
            button(type: "button", class: "btn primary", title: "Play / pause (Space)", data_triptych__audio_editor_target: "playBtn",
                   data_action: "click->triptych--audio-editor#togglePlay") { "Play" }
            button(type: "button", class: "btn", title: "Play the selection (S)", data_action: "click->triptych--audio-editor#playSelection") { "Play selection" }
            label(class: "chk") do
              input(type: "checkbox", data_triptych__audio_editor_target: "loop", data_action: "change->triptych--audio-editor#loopChanged")
              plain " loop"
            end
            span(class: "sep")
            button(type: "button", class: "btn", title: "Drop a marker at the playhead (M)", data_action: "click->triptych--audio-editor#addMarker") { "Marker (M)" }
            button(type: "button", class: "btn", title: "Delete the selected marker (Delete)", data_action: "click->triptych--audio-editor#deleteMarker") { "Delete marker" }
            label(class: "chk", title: "Snap dragged/dropped markers to the nearest zero crossing so cuts do not click") do
              input(type: "checkbox", checked: true, data_triptych__audio_editor_target: "snap")
              plain " snap to zero-crossing"
            end
            span(class: "sep")
            button(type: "button", class: "btn", title: "Save the selection as a clip (C)", data_action: "click->triptych--audio-editor#clipSelection") { "Clip selection (C)" }
            button(type: "button", class: "btn", title: "Create one clip per span between markers", data_action: "click->triptych--audio-editor#splitAtMarkers") { "Split at markers" }
            button(type: "button", class: "btn", title: "Split at markers and render each span to its own new file", data_action: "click->triptych--audio-editor#splitAndRender") { "Split + render files" }
            span(class: "grow")
            div(class: "zoom") do
              button(type: "button", class: "btn", aria_label: "Zoom out", title: "Zoom out (-)", data_action: "click->triptych--audio-editor#zoomOut") { "−" }
              input(type: "range", min: 0, max: 1000, value: 0, aria_label: "Zoom", data_triptych__audio_editor_target: "zoom",
                    data_action: "input->triptych--audio-editor#zoomSlider")
              button(type: "button", class: "btn", aria_label: "Zoom in", title: "Zoom in (=)", data_action: "click->triptych--audio-editor#zoomIn") { "+" }
              button(type: "button", class: "btn ghost", title: "Fit whole file (0)", data_action: "click->triptych--audio-editor#zoomFit") { "Fit" }
              span(class: "meta", data_triptych__audio_editor_target: "zoomReadout")
            end
          end

          div(class: "markers") do
            h2 { "Markers" }
            ul(class: "marker-list", data_triptych__audio_editor_target: "markerList")
            p(class: "hint", data_triptych__audio_editor_target: "markerHint") do
              plain "Drop markers while the track plays (M), or drag them on the waveform. Selected marker: ←/→ nudge 10 ms, Shift 1 ms, Alt 0.1 ms."
            end
          end
        end
      end

      def render_sequencer
        section(class: "seq") do
          div(class: "seq-head") do
            h2 { "Sequence" }
            select(class: "f-input", aria_label: "Sequence", data_triptych__audio_editor_target: "seqSelect",
                   data_action: "change->triptych--audio-editor#selectSequence")
            input(type: "text", class: "f-input", aria_label: "Sequence name", data_triptych__audio_editor_target: "seqName",
                  data_action: "change->triptych--audio-editor#renameSequence")
            button(type: "button", class: "btn", data_action: "click->triptych--audio-editor#newSequence") { "New sequence" }
            button(type: "button", class: "btn ghost", data_action: "click->triptych--audio-editor#deleteSequence") { "Delete sequence" }
            span(class: "grow")
            label(class: "chk", title: "Overlap each clip with the next. 0 = hard butt join.") do
              plain "crossfade "
              input(type: "number", min: 0, max: 30, step: 0.05, value: 0, class: "f-input num",
                    data_triptych__audio_editor_target: "crossfade", data_action: "change->triptych--audio-editor#crossfadeChanged")
              plain " s"
            end
            select(class: "f-input", aria_label: "Output format", data_triptych__audio_editor_target: "format") do
              option(value: "mp3") { "mp3 (q2)" }
              option(value: "flac") { "flac" }
              option(value: "wav") { "wav 16-bit" }
            end
            button(type: "button", class: "btn", data_triptych__audio_editor_target: "previewBtn",
                   data_action: "click->triptych--audio-editor#previewSequence") { "Preview" }
            button(type: "button", class: "btn primary", title: "Render a NEW audio file — nothing is overwritten",
                   data_action: "click->triptych--audio-editor#renderSequence") { "Render new track" }
          end
          div(class: "seq-track", tabindex: 0, aria_label: "Sequence. Drop clips here.", data_triptych__audio_editor_target: "track",
              data_action: "dragover->triptych--audio-editor#trackDragOver dragleave->triptych--audio-editor#trackDragLeave drop->triptych--audio-editor#trackDrop")
          div(class: "seq-foot") do
            span(class: "meta", data_triptych__audio_editor_target: "seqTotal")
            span(class: "meta", data_triptych__audio_editor_target: "diskNote")
          end
          ul(class: "renders", aria_label: "Render jobs", data_triptych__audio_editor_target: "renders")
        end
      end

      def css
        <<~CSS
          :root {
            --cyc-black: #04040a; --cobalt-deep: #101a3c; --cobalt: #2a3a6f; --rose: #5b2c46; --rose-light: #e08aa5;
            --amber: #ffb45e; --amber-dim: #8a6233; --violet: #a78bfa; --cyc-white: #e8f4ff;
            --cyc-white-dim: rgba(232,244,255,0.62); --line: rgba(232,244,255,0.16);
            --font-display: 'Saira Stencil One', Impact, sans-serif;
            --font-mono: 'IBM Plex Mono', ui-monospace, 'SF Mono', monospace;
          }
          * { margin: 0; padding: 0; box-sizing: border-box; }
          body { font-family: var(--font-mono); background: linear-gradient(to top, #04040a 0%, #060714 100%); color: var(--cyc-white); font-size: 0.75rem; line-height: 1.5; min-height: 100vh; }
          .sr-only { position: absolute; width: 1px; height: 1px; overflow: hidden; clip: rect(0 0 0 0); white-space: nowrap; }
          .ae { min-height: 100vh; padding: 20px 28px 40px; display: flex; flex-direction: column; gap: 16px; }
          .topbar { display: flex; justify-content: space-between; align-items: baseline; gap: 24px; padding-bottom: 14px; border-bottom: 1px solid var(--line); }
          h1 { font-family: var(--font-display); font-size: clamp(1.5rem, 4vw, 2rem); letter-spacing: 0.14em; text-transform: uppercase; font-weight: 400; }
          h2 { font-size: 0.6875rem; text-transform: uppercase; letter-spacing: 0.14em; color: var(--cyc-white-dim); font-weight: 600; display: flex; align-items: baseline; gap: 10px; }
          nav { display: flex; gap: 16px; }
          nav a { color: var(--cyc-white-dim); text-decoration: none; font-size: 0.75rem; text-transform: uppercase; letter-spacing: 0.12em; }
          nav a:hover, nav a:focus-visible { color: var(--amber); outline: none; }
          .flash { padding: 8px 14px; border: 1px solid var(--cobalt); color: var(--amber); background: rgba(255,180,94,0.06); }
          .flash.error { color: var(--rose-light); border-color: var(--rose); background: rgba(224,138,165,0.08); }
          .hint, .meta { color: var(--cyc-white-dim); font-size: 0.6875rem; font-weight: 400; text-transform: none; letter-spacing: 0; }
          .grow { flex: 1; }
          .sep { width: 1px; align-self: stretch; background: var(--line); margin: 0 4px; }

          .btn { background: rgba(232,244,255,0.06); border: 1px solid rgba(232,244,255,0.28); color: var(--cyc-white); font-family: var(--font-mono); font-size: 0.6875rem; text-transform: uppercase; letter-spacing: 0.08em; padding: 6px 12px; cursor: pointer; transition: border-color 180ms, color 180ms, background 180ms; white-space: nowrap; }
          .btn:hover, .btn:focus-visible { border-color: var(--amber); color: var(--amber); outline: none; }
          .btn.primary { background: var(--amber); border-color: var(--amber); color: #04040a; font-weight: 600; }
          .btn.primary:hover, .btn.primary:focus-visible { background: #ffc87e; color: #04040a; }
          .btn.ghost { border-color: transparent; color: var(--cyc-white-dim); }
          .btn:disabled { opacity: 0.4; cursor: not-allowed; }
          .btn.small { padding: 2px 7px; font-size: 0.625rem; }
          .f-input { background: rgba(232,244,255,0.06); border: 1px solid rgba(232,244,255,0.26); color: var(--cyc-white); font-family: var(--font-mono); font-size: 0.6875rem; padding: 5px 8px; min-width: 0; }
          .f-input:focus { outline: none; border-color: var(--amber); }
          .f-input.num { width: 64px; }
          .chk { display: inline-flex; align-items: center; gap: 4px; color: var(--cyc-white-dim); cursor: pointer; white-space: nowrap; }
          input[type=checkbox] { accent-color: var(--amber); }
          input[type=range] { accent-color: var(--amber); }

          .workbench { display: grid; grid-template-columns: 320px minmax(0, 1fr); gap: 20px; align-items: start; }
          .rail { display: flex; flex-direction: column; gap: 16px; max-height: calc(100vh - 360px); min-height: 360px; overflow-y: auto; scrollbar-width: thin; }
          .rail-sec { display: flex; flex-direction: column; gap: 8px; border: 1px solid var(--line); padding: 10px; background: rgba(232,244,255,0.02); }
          .drop { display: block; border: 1px dashed rgba(232,244,255,0.34); padding: 14px 10px; text-align: center; color: var(--cyc-white-dim); cursor: pointer; transition: border-color 160ms, background 160ms; }
          .drop:hover, .drop.over, .drop:focus-within { border-color: var(--amber); background: rgba(255,180,94,0.06); }
          .link { color: var(--amber); text-decoration: underline; }
          .list, .lib-results, .marker-list, .renders { list-style: none; display: flex; flex-direction: column; gap: 5px; }
          .row { display: flex; align-items: center; gap: 8px; padding: 6px 8px; border: 1px solid var(--line); background: rgba(16,26,60,0.35); cursor: pointer; }
          .row:hover { border-color: var(--amber-dim); }
          .row.active { border-color: var(--amber); background: rgba(255,180,94,0.09); }
          .row.missing { opacity: 0.5; }
          .row .ttl { flex: 1; min-width: 0; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
          .row .sub { color: var(--cyc-white-dim); font-size: 0.625rem; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
          .row .stack { flex: 1; min-width: 0; display: flex; flex-direction: column; }
          .clip-row { cursor: grab; }
          .clip-row.dragging { opacity: 0.35; }
          .tag { font-size: 0.5625rem; padding: 0 5px; border: 1px solid rgba(232,244,255,0.26); color: var(--cyc-white-dim); text-transform: uppercase; letter-spacing: 0.06em; }
          .tag.render { color: var(--amber); border-color: var(--amber-dim); }
          .icon-btn { background: none; border: 1px solid transparent; color: var(--cyc-white-dim); font-family: var(--font-mono); font-size: 0.75rem; cursor: pointer; padding: 1px 6px; }
          .icon-btn:hover, .icon-btn:focus-visible { color: var(--amber); border-color: var(--amber-dim); outline: none; }
          .icon-btn.danger:hover, .icon-btn.danger:focus-visible { color: var(--rose-light); border-color: var(--rose); }
          .empty { color: var(--cyc-white-dim); padding: 6px 2px; }

          .editor { display: flex; flex-direction: column; gap: 12px; min-width: 0; }
          .ed-head { display: flex; justify-content: space-between; align-items: flex-end; gap: 16px; flex-wrap: wrap; }
          .ed-title { display: flex; flex-direction: column; min-width: 0; flex: 1; }
          .name-input { background: transparent; border: none; border-bottom: 1px solid transparent; color: var(--cyc-white); font-family: var(--font-display); font-size: 1.25rem; letter-spacing: 0.1em; text-transform: uppercase; width: 100%; padding: 2px 0; }
          .name-input:hover:not(:disabled), .name-input:focus { border-bottom-color: var(--amber); outline: none; }
          .readout { display: flex; align-items: baseline; gap: 16px; }
          .time { font-size: 1.5rem; font-weight: 500; font-variant-numeric: tabular-nums; color: var(--amber); }
          .sel { color: var(--cyc-white-dim); font-variant-numeric: tabular-nums; }
          .empty-wave { border: 1px dashed var(--line); padding: 70px 20px; text-align: center; color: var(--cyc-white-dim); }
          .wave-wrap { display: flex; flex-direction: column; gap: 6px; }
          canvas { display: block; width: 100%; }
          .overview { height: 44px; border: 1px solid var(--line); cursor: ew-resize; background: rgba(4,4,10,0.6); }
          .wave-box { border: 1px solid var(--line); background: rgba(4,4,10,0.7); height: 240px; position: relative; }
          .wave { width: 100%; height: 100%; cursor: crosshair; touch-action: none; }
          .wave:focus-visible { outline: 1px solid var(--amber); outline-offset: 2px; }
          .toolbar { display: flex; flex-wrap: wrap; gap: 8px; align-items: center; }
          .zoom { display: flex; align-items: center; gap: 6px; }
          .zoom input[type=range] { width: 140px; }
          .markers { display: flex; flex-direction: column; gap: 6px; }
          .marker-list { flex-direction: row; flex-wrap: wrap; }
          .marker { display: flex; align-items: center; gap: 6px; padding: 3px 6px; border: 1px solid var(--line); background: rgba(16,26,60,0.35); }
          .marker.active { border-color: var(--amber); }
          .marker .idx { color: var(--amber); font-weight: 600; }
          .marker input { background: transparent; border: none; border-bottom: 1px solid var(--line); color: var(--cyc-white); font-family: var(--font-mono); font-size: 0.6875rem; width: 7.2em; font-variant-numeric: tabular-nums; }
          .marker input.lbl { width: 8em; color: var(--cyc-white-dim); }
          .marker input:focus { outline: none; border-bottom-color: var(--amber); }

          .seq { border: 1px solid var(--line); background: rgba(232,244,255,0.02); padding: 12px; display: flex; flex-direction: column; gap: 10px; }
          .seq-head { display: flex; flex-wrap: wrap; gap: 8px; align-items: center; }
          .seq-track { display: flex; gap: 6px; align-items: stretch; overflow-x: auto; min-height: 112px; padding: 8px; border: 1px dashed rgba(232,244,255,0.3); background: rgba(4,4,10,0.55); scrollbar-width: thin; position: relative; }
          .seq-track.over { border-color: var(--amber); background: rgba(255,180,94,0.05); }
          .seq-empty { margin: auto; color: var(--cyc-white-dim); }
          .block { flex: 0 0 auto; min-width: 140px; display: flex; flex-direction: column; gap: 4px; padding: 6px 8px; border: 1px solid var(--cobalt); background: rgba(42,58,111,0.35); cursor: grab; position: relative; }
          .block:hover, .block:focus-within { border-color: var(--amber-dim); }
          .block.dragging { opacity: 0.35; }
          .block.playing { border-color: var(--amber); background: rgba(255,180,94,0.14); }
          .block .top { display: flex; align-items: center; gap: 4px; }
          .block .nm { flex: 1; min-width: 0; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
          .block .dur { color: var(--amber); font-variant-numeric: tabular-nums; }
          .block .fields { display: grid; grid-template-columns: repeat(3, 1fr); gap: 4px; }
          .block .fields label { display: flex; flex-direction: column; font-size: 0.5625rem; color: var(--cyc-white-dim); text-transform: uppercase; letter-spacing: 0.06em; }
          .block .fields input { width: 100%; background: rgba(4,4,10,0.55); border: 1px solid var(--line); color: var(--cyc-white); font-family: var(--font-mono); font-size: 0.6875rem; padding: 2px 3px; }
          .block .fields input:focus { outline: none; border-color: var(--amber); }
          .drop-mark { flex: 0 0 3px; background: var(--amber); align-self: stretch; }
          .seq-foot { display: flex; justify-content: space-between; gap: 12px; }
          .renders .job { display: flex; align-items: center; gap: 10px; padding: 5px 8px; border: 1px solid var(--line); }
          .renders .job.failed { border-color: var(--rose); color: var(--rose-light); }
          .renders .job.done { border-color: var(--amber-dim); }
          .renders .job .st { text-transform: uppercase; letter-spacing: 0.08em; font-size: 0.625rem; }
          .renders .job button { margin-left: auto; }

          @media (max-width: 960px) { .workbench { grid-template-columns: 1fr; } .rail { max-height: none; } .ae { padding: 14px; } }
          @media (prefers-reduced-motion: reduce) { * { transition: none !important; } }
        CSS
      end
    end
  end
end
