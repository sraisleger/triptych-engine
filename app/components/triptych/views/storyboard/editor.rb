# frozen_string_literal: true

module Triptych
  module Views
    module Storyboard
      # Board contact sheet + Scene editor (S1–S6). Server forms are the
      # source of truth; the timeline, auto-growing textareas, drop zones,
      # and inline split are progressively enhanced by storyboard_timeline.
      class Editor < Triptych::ApplicationComponent
        STYLESET_KEYS = {
          "meantime" => "meantime",
          "blind_love_atheist" => "blind_love",
          "entropy_and_atrophy" => "entropy"
        }.freeze

        TRANSITION_OPTIONS = [
          ["cut", "Cut — hard cut (default)"],
          ["dissolve", "Dissolve — cross-dissolve"],
          ["fade_black", "Fade to black"],
          ["crossfade", "Slow crossfade"],
          ["iris_in", "Iris in (silent film)"],
          ["iris_out", "Iris out (silent film)"],
          ["match_cut", "Match cut (visual rhyme)"]
        ].freeze

        def initialize(board:, scene:, item:, timing:, waveform_url:, token:, notice: nil, batch: nil, timing_changed: false, triptych: nil, shuffle: false, projection: nil, export_state: nil)
          @board, @scene, @item, @timing, @waveform_url, @batch = board, scene, item, timing, waveform_url, batch
          @token, @notice = token, notice
          @timing_changed = timing_changed
          @triptych = triptych
          @shuffle = shuffle
          @projection = projection
          @export_state = export_state
        end

        def view_template
          doctype
          html do
            head do
              title { @scene ? "#{@scene.name} — #{@board.name}" : "Storyboard — #{@board.name}" }
              meta(name: "viewport", content: "width=device-width, initial-scale=1")
              csrf_meta_tags
              if styleset
                link(rel: "preconnect", href: "https://fonts.googleapis.com")
                link(rel: "preconnect", href: "https://fonts.gstatic.com", crossorigin: true)
                link(rel: "stylesheet", href: styleset.fonts_url)
              end
              style { raw(Phlex::SGML::SafeValue.new(css)) }
              javascript_importmap_tags
              script(type: "module") { raw(Phlex::SGML::SafeValue.new('import "triptych"')) }
            end
            body do
              render_header
              p(class: "notice", role: "status") { @notice } if @notice
              if @timing_changed
                div(class: "timing-warning", role: "alert") { "timing changed since frames were placed — re-profiling detected. approved frames were not moved; review placements." }
              end
              if @scene then render_scene else render_board end
            end
          end
        end

        private

        def styleset
          key = STYLESET_KEYS[@board.realm]
          key && Triptych::Stylesets.fetch(key)
        rescue StandardError
          nil
        end

        # ── Header ───────────────────────────────────────────────────────────
        # No wireless link. When inside a scene, `← board` sits on the left
        # and the 3 realm links on the far right jump directly to the parallel
        # version of the same song across realms.
        def render_header
          header(class: "topbar") do
            div(class: "head-left") do
              if @scene
                a(class: "back-board", href: "/trip/storyboard/#{@board.realm}") { "← board" }
              end
              h1 { @scene ? @scene.name : "Storyboard / #{@board.name}" }
            end
            nav(class: "realm-nav", aria_label: "Realms") do
              Triptych::Storyboard::Board::REALMS.each do |r|
                href = if @scene
                  base = "/trip/storyboard/#{r}/#{@scene.song_key}"
                  @triptych ? "#{base}?view=triptych" : base
                else
                  "/trip/storyboard/#{r}"
                end
                a(class: "realm-pill #{'on' if r == @board.realm}", href: href) { r.tr("_", " ") }
              end
            end
          end
        end

        # ── Board contact sheet ──────────────────────────────────────────────

        def render_board
          return render_shuffle if @shuffle

          section(class: "board-wrap") do
            div(class: "board-meta") do
              h2 { "seventeen dreams — alphabetical, not ordered" }
              span(class: "coverage") { coverage_text }
              a(class: "triptych-link", href: "/trip/storyboard/#{@board.realm}?shuffle=1") { "shuffle-5" }
            end
            render_sequence if @projection
            render_batch_panel if @batch
            div(class: "grid") do
              @board.scenes.sort_by(&:song_key).each { |scene| render_scene_card(scene) }
            end
          end
        end

        def coverage_text
          scenes = @board.scenes.to_a
          approved = scenes.count { |s| s.frames.any?(&:approved?) }
          lane_keys = @board.lane ? @board.lane.items.map { |i| Triptych::Radio::SongKey.for(i) } : []
          have_audio = scenes.count { |s| lane_keys.include?(s.song_key) }
          "#{approved}/#{scenes.size} scenes approved · #{have_audio}/#{scenes.size} in soundtrack lane"
        end

        def render_shuffle
          five = @board.scenes.to_a.shuffle(random: Random.new(@shuffle.to_i)).first(5)
          section(class: "board-wrap") do
            div(class: "scenerow") do
              a(class: "back-board", href: "/trip/storyboard/#{@board.realm}") { "← board" }
              h2 { "shuffle-5 stress test" }
              a(class: "triptych-link", href: "/trip/storyboard/#{@board.realm}?shuffle=#{rand(100_000)}") { "↻ reshuffle" }
            end
            p(class: "rail-note") { "any five cards in any order must still read as a dream-map — no fixed sequence, no resolution arc" }
            div(class: "grid") do
              five.each { |scene| render_scene_card(scene) }
            end
          end
        end

        def render_batch_panel
          div(class: "batch-panel") do
            strong { "generation" }
            span { " · #{@batch[:missing]} missing · #{@batch[:pending]} generating · canary: #{@batch[:canary_state]}#{@batch[:unlocked] ? ' · batch unlocked' : ''}" }
            if @batch[:canary_state] == "not_started"
              form(action: "/trip/storyboard/boards/#{@board.id}/canary", method: "post") do
                input(type: "hidden", name: "authenticity_token", value: @token)
                button(class: "btn-sm") { "generate canary plate" }
              end
            end
            if @batch[:unlocked] && @batch[:missing].positive?
              form(action: "/trip/storyboard/boards/#{@board.id}/batch", method: "post") do
                input(type: "hidden", name: "authenticity_token", value: @token)
                button(class: "btn-sm") { "generate missing batch (#{@batch[:missing]})" }
              end
            end
            if @batch[:canary_plate]&.ready? && !@batch[:unlocked]
              span(class: "hint") { " — approve the canary frame to unlock batch generation" }
            end
          end
        end

        def render_scene_card(scene)
          live = scene.frames.select { |f| f.status != "retired" }
          frame = live.find(&:approved?) || live.first
          plate = frame&.active_plate
          state = frame.nil? ? "empty" : (live.any?(&:approved?) ? "approved" : (plate&.frmt == "stub" ? "stub" : "draft"))
          a(class: "card #{state}", href: "/trip/storyboard/#{@board.realm}/#{scene.song_key}") do
            if plate&.thumb_url_or_stream
              img(src: plate.thumb_url_or_stream, alt: scene.name, loading: "lazy")
            else
              div(class: "stubart") { scene.intertitle.to_s }
            end
            strong { scene.name }
            small { "#{live.size} frame#{'s' if live.size != 1} · #{state}" }
            lint_count = Triptych::Storyboard::RhymeLint.for_scene(scene).size
            small(class: "lintchip", title: "rhyme lint warnings") { "⚠ #{lint_count}" } if lint_count.positive?
          end
        end

        # ── Scene Tabs & Editor ──────────────────────────────────────────────

        def render_scene_tabs
          div(class: "scene-tabs") do
            div(class: "tab-group", role: "tablist") do
              a(class: "tab #{'active' unless @triptych}", href: "/trip/storyboard/#{@board.realm}/#{@scene.song_key}", role: "tab") { "Scene Editor" }
              a(class: "tab #{'active' if @triptych}", href: "/trip/storyboard/#{@board.realm}/#{@scene.song_key}?view=triptych", role: "tab") { "Elsewhere (3 Realms)" }
            end
            div(class: "tab-meta") do
              render_quality_badge
              Triptych::Storyboard::RhymeLint.for_scene(@scene).each do |w|
                span(class: "lintflag", data: { tip: w.rule }) { "⚠ #{w.message}" }
              end
            end
          end
        end

        def render_scene
          if @triptych
            section(class: "scene-wrap") do
              render_scene_tabs
              render_triptych_row
            end
            return
          end

          live_frames = @scene.frames.select { |f| f.status != "retired" }
          section(
            class: "scene-wrap",
            data: {
              controller: "triptych--storyboard-timeline",
              "triptych--storyboard-timeline-audio-url-value": @item&.stream_url.to_s,
              "triptych--storyboard-timeline-pending-value": scene_has_pending? || @export_state&.dig("state") == "rendering"
            }
          ) do
            render_scene_tabs
            render_timeline(live_frames)
            div(class: "editor-grid") do
              div(class: "frames-col") do
                render_workflow_help
                live_frames.each_with_index { |f, idx| render_frame(f, idx) }
                div(class: "frames-footer") do
                  form(action: "/trip/storyboard/scenes/#{@scene.id}/draft_structure", method: "post") do
                    input(type: "hidden", name: "authenticity_token", value: @token)
                    button(class: "btn-ghost") { "Draft from structure (replaces draft frames)" }
                  end
                end
                render_export_panel
              end
              render_notes_panel
              render_lyrics_rail
            end
            render_plate_modal
          end
        end

        def render_quality_badge
          return span(class: "badge none") { "NO AUDIO IN LANE" } unless @item
          q = @timing&.quality || "none"
          cov = @timing&.coverage
          label = q.upcase
          label += " #{(cov * 100).round}%" if cov && q == "measured"
          span(class: "badge #{q}", title: @timing&.warnings&.join("; ")) { label }
        end

        def scene_has_pending?
          @scene.frames.any? { |f| f.plates.any? { |p| p.status == "pending" } }
        end

        # ── Visual Timeline & Transport ──────────────────────────────────────

        def render_timeline(live_frames)
          return unless @item && @timing&.duration_ms.to_i.positive?
          duration = @timing.duration_ms
          snap_json = JSON.generate(@timing.snap_targets)
          div(class: "timeline", data: { "triptych--storyboard-timeline-target": "lane", duration_ms: duration, snap_targets: snap_json }) do
            # Waveform + playhead
            div(class: "tl-wave", data: { "triptych--storyboard-timeline-target": "scrubber", action: "click->triptych--storyboard-timeline#scrub" }) do
              img(src: @waveform_url, alt: "waveform", draggable: false) if @waveform_url
              div(class: "tl-playhead", data: { "triptych--storyboard-timeline-target": "playhead" }) { "" }
            end
            # Dedicated visual Frame Range track
            div(class: "tl-frames-track") do
              live_frames.each_with_index do |f, idx|
                next unless f.in_ms
                eff_out = f.out_ms || duration
                left = (f.in_ms.to_f / duration * 100).round(3)
                width = [((eff_out - f.in_ms).to_f / duration * 100).round(3), 1.5].max
                plate = f.active_plate
                div(
                  class: "tl-frame #{f.status}",
                  style: "left:#{left}%;width:#{width}%",
                  title: "F#{idx + 1} · #{format_timecode(f.in_ms)}–#{format_timecode(eff_out)} — drag to move, edges to resize",
                  data: {
                    "triptych--storyboard-timeline-target": "tlFrame",
                    frame_id: f.id,
                    in_ms: f.in_ms,
                    out_ms: eff_out,
                    action: "pointerdown->triptych--storyboard-timeline#startDrag click->triptych--storyboard-timeline#selectFrame"
                  }
                ) do
                  div(class: "tl-edge l", data: { edge: "left" }) { "" }
                  if plate&.thumb_url_or_stream
                    img(class: "tl-thumb", src: plate.thumb_url_or_stream, alt: "", draggable: false)
                  end
                  span(class: "tl-label") { "F#{idx + 1} · #{format_ms(f.in_ms)}–#{format_ms(eff_out)}" }
                  div(class: "tl-edge r", data: { edge: "right" }) { "" }
                end
              end
              div(class: "tl-playhead track", data: { "triptych--storyboard-timeline-target": "playhead" }) { "" }
            end
            render_section_row(duration)
            render_lines_row(duration)
            render_beats_row(duration)
            # Transport bar with icon buttons & popovers
            div(class: "tl-transport") do
              button(type: "button", class: "icon-btn play-btn", data: { action: "triptych--storyboard-timeline#toggle", tip: "Play / Pause (Space)" }, aria_label: "Play or pause") do
                raw(Phlex::SGML::SafeValue.new(icon_play))
              end
              div(class: "clock-readout") do
                span(data: { "triptych--storyboard-timeline-target": "clock" }) { "0:00.000" }
                span(class: "clock-total") { " / #{format_timecode(duration)}" }
              end
              div(class: "tl-tools") do
                button(type: "button", class: "icon-btn layer-btn", data: { "triptych--storyboard-timeline-target": "linesBtn", action: "triptych--storyboard-timeline#toggleLines", tip: "Lyric lines layer (L)" }, aria_label: "Toggle lyric lines layer") do
                  raw(Phlex::SGML::SafeValue.new(icon_lines))
                  span(class: "key-tag") { "L" }
                end
                button(type: "button", class: "icon-btn layer-btn", data: { "triptych--storyboard-timeline-target": "beatsBtn", action: "triptych--storyboard-timeline#toggleBeats", tip: "Beat grid layer (B)" }, aria_label: "Toggle beat grid layer") do
                  raw(Phlex::SGML::SafeValue.new(icon_beats))
                  span(class: "key-tag") { "B" }
                end
                if live_frames.any?
                  form(
                    action: "/trip/storyboard/frames/#{live_frames.first.id}/split",
                    method: "post",
                    class: "inline-split-form",
                    data: { "triptych--storyboard-timeline-target": "splitForm" }
                  ) do
                    input(type: "hidden", name: "authenticity_token", value: @token)
                    input(type: "hidden", name: "at_ms", value: "", data: { "triptych--storyboard-timeline-target": "splitms" })
                    button(type: "button", class: "icon-btn split-btn", data: { action: "triptych--storyboard-timeline#splitAtPlayhead", tip: "Split selected frame at playhead" }, aria_label: "Split at playhead") do
                      raw(Phlex::SGML::SafeValue.new(icon_scissors))
                    end
                  end
                end
              end
              span(class: "tl-hint") { "Space play · ←/→ ±5s · L/B layers · Drag frame edges to resize" }
            end
          end
        end

        def render_section_row(duration)
          return if @timing.sections.empty?
          div(class: "tl-row sections") do
            @timing.sections.each do |sec|
              left = (sec["start_ms"].to_f / duration * 100).round(3)
              width = ((sec["end_ms"] - sec["start_ms"]).to_f / duration * 100).round(3)
              div(class: "tl-section#{' est' if sec['estimated']}", style: "left:#{left}%;width:#{width}%", title: "#{sec['label']} #{format_timecode(sec['start_ms'])}–#{format_timecode(sec['end_ms'])}") { sec["label"].to_s[0, 18] }
            end
          end
        end

        def render_lines_row(duration)
          return if @timing.lines.empty?
          div(class: "tl-row lines", style: "display:none", data: { "triptych--storyboard-timeline-target": "linesLayer" }) do
            @timing.lines.each do |line|
              left = (line["start_ms"].to_f / duration * 100).round(3)
              width = [((line["end_ms"] - line["start_ms"]).to_f / duration * 100).round(3), 0.3].max
              div(class: "tl-line", style: "left:#{left}%;width:#{width}%", title: line["text"].to_s) { "" }
            end
          end
        end

        def render_beats_row(duration)
          return if @timing.beats_ms.empty?
          div(class: "tl-row beats", style: "display:none", data: { "triptych--storyboard-timeline-target": "beatsLayer" }) do
            @timing.beats_ms.each do |b|
              left = (b.to_f / duration * 100).round(3)
              div(class: "tl-beat", style: "left:#{left}%") { "" }
            end
          end
        end

        # ── Lyrics Rail ──────────────────────────────────────────────────────

        def render_lyrics_rail
          return unless @timing&.lines&.any?
          aside(class: "lyrics-rail") do
            h3 { "lyrics reference" }
            if @timing.estimated?
              p(class: "rail-note") { "estimated alignment — distributed from lyric sheet structure, not measured" }
            end
            p(class: "rail-note") { "click any line to seek · reference only" }
            div(class: "lyrics-list") do
              @timing.lines.each do |line|
                div(class: "lyric-line", data: { ms: line["start_ms"], start_ms: line["start_ms"], end_ms: line["end_ms"], "triptych--storyboard-timeline-target": "lyricLine", action: "click->triptych--storyboard-timeline#seek" }) do
                  span(class: "lt") { format_ms(line["start_ms"]) }
                  span(class: "lx") { line["text"].to_s }
                end
              end
            end
          end
        end

        def format_ms(ms)
          total = ms.to_i / 1000
          "#{total / 60}:#{(total % 60).to_s.rjust(2, '0')}"
        end

        def format_timecode(ms)
          return "" if ms.nil?
          val = ms.to_i
          total_sec = val / 1000
          rem = (val % 1000).to_s.rjust(3, "0")
          "#{total_sec / 60}:#{(total_sec % 60).to_s.rjust(2, '0')}.#{rem}"
        end

        def render_suggestions
          return unless @timing&.sections&.any?
          kinds = @timing.sections.map { |sec| sec["label"].to_s.downcase }
          hints = []
          hints << "vocal sections present — consider holds/slow push-ins over lyric lines" if kinds.any? { |k| k =~ /verse|chorus|hook/ }
          hints << "instrumental passages — candidates for cuts, pans, or elsewhere dips" if kinds.any? { |k| k =~ /intro|outro|instrumental|bridge|break/ }
          return if hints.empty?
          div(class: "suggestions") do
            strong { "pacing hints" }
            hints.each { |h| p { h } }
          end
        end

        # ── Elsewhere Triptych Row ───────────────────────────────────────────

        def render_triptych_row
          audio = @triptych.find { |c| c[:item]&.stream_url.present? }
          div(class: "triptych-row", data: { controller: "triptych--storyboard-timeline", "triptych--storyboard-timeline-audio-url-value": audio ? audio[:item].stream_url.to_s : "", "triptych--storyboard-timeline-pending-value": false }) do
            p(class: "rail-note") { "proportional alignment across renditions · playhead follows #{audio ? audio[:board].realm.tr('_', ' ') : 'no audio'}" }
            ref_duration = audio ? audio[:timing].duration_ms.to_i : 0
            div(class: "timeline", data: { "triptych--storyboard-timeline-target": "lane", duration_ms: ref_duration, snap_targets: "[]" }) do
              div(class: "tl-wave", data: { "triptych--storyboard-timeline-target": "scrubber", action: "click->triptych--storyboard-timeline#scrub" }) do
                div(class: "tl-playhead", data: { "triptych--storyboard-timeline-target": "playhead" }) { "" }
              end
              div(class: "tl-transport") do
                button(type: "button", class: "icon-btn play-btn", data: { action: "triptych--storyboard-timeline#toggle", tip: "Play / Pause" }, aria_label: "Play or pause") do
                  raw(Phlex::SGML::SafeValue.new(icon_play))
                end
                span(class: "clock-readout", data: { "triptych--storyboard-timeline-target": "clock" }) { "0:00.000" }
                span(class: "tl-hint") { "scrubbing seeks the shared playhead; columns stay proportional" }
              end
            end
            div(class: "triptych-cols") do
              @triptych.each { |col| render_triptych_col(col, ref_duration) }
            end
          end
        end

        def render_triptych_col(col, ref_duration)
          scene = col[:scene]
          timing = col[:timing]
          duration = timing&.duration_ms.to_i.positive? ? timing.duration_ms : ref_duration
          div(class: "triptych-col #{col[:board].realm}") do
            h3 do
              a(href: "/trip/storyboard/#{col[:board].realm}/#{scene.song_key}") { col[:board].realm.tr("_", " ") }
            end
            div(class: "colframes") do
              if duration.positive?
                scene.frames.select { |f| f.status != "retired" && f.in_ms && f.out_ms }.each do |f|
                  left = (f.in_ms.to_f / duration * 100).round(3)
                  width = ((f.out_ms - f.in_ms).to_f / duration * 100).round(3)
                  plate = f.active_plate
                  div(class: "colframe #{f.status}", style: "left:#{left}%;width:#{width}%", title: "#{f.name} — #{plate ? 'plate' : 'no plate'}") do
                    if plate&.thumb_url_or_stream
                      img(src: plate.thumb_url_or_stream, loading: "lazy")
                    else
                      span { scene.intertitle.to_s[0, 20] }
                    end
                  end
                end
              else
                span(class: "rail-note") { "no audio in lane" }
              end
            end
            render_col_lint(scene)
            form(class: "colnotes", action: "/trip/storyboard/scenes/#{scene.id}", method: "post", data: { action: "focusin->triptych--storyboard-timeline#snapshot focusout->triptych--storyboard-timeline#autosubmit" }) do
              input(type: "hidden", name: "authenticity_token", value: @token)
              input(type: "hidden", name: "_method", value: "patch")
              label do
                span { "elsewhere cue" }
                textarea(name: "elsewhere", class: "autogrow", data: { "triptych--storyboard-timeline-target": "autogrow", action: "input->triptych--storyboard-timeline#autogrow", min_height: 76 }) { scene.elsewhere.to_s }
              end
              label do
                span { "motif" }
                textarea(name: "motif", class: "autogrow", data: { "triptych--storyboard-timeline-target": "autogrow", action: "input->triptych--storyboard-timeline#autogrow", min_height: 76 }) { scene.motif.to_s }
              end
            end
          end
        end

        def render_col_lint(scene)
          warnings = Triptych::Storyboard::RhymeLint.for_scene(scene)
          return if warnings.empty?
          div(class: "lint") do
            warnings.each { |w| p(title: w.rule) { "⚠ #{w.message}" } }
          end
        end

        def render_sequence
          return if @projection[:segments].empty?
          total = @projection[:total_ms].to_i
          div(class: "sequence") do
            h3 { "sequence — current lane order projection" }
            div(class: "seqstrip") do
              @projection[:segments].each do |seg|
                width = total.positive? ? (seg.duration_ms.to_f / total * 100).round(2) : 5
                approved = seg.frames.size
                cls = seg.scene.nil? ? "missing" : (approved.positive? ? "approved" : "draft")
                a(class: "seqblock #{cls}", style: "width:#{[width, 3].max}%", href: seg.scene ? "/trip/storyboard/#{@board.realm}/#{seg.song_key}" : "#", title: "#{seg.song_key} — #{approved} approved frames") do
                  span { seg.song_key.tr("-", " ")[0, 18] }
                end
              end
            end
          end
        end

        def render_export_panel
          approved = @scene.frames.approved.count
          renderable = @scene.frames.approved.count do |f|
            f.active_plate&.ready? && f.active_plate.file_path.present?
          end
          div(class: "export-panel") do
            strong { "animatic export" }
            if renderable.zero?
              note = if approved.positive?
                " — #{approved} frame#{approved == 1 ? ' is' : 's are'} approved but #{approved == 1 ? 'it has' : 'they have'} no imagery yet. Generate or upload a plate and activate it first."
              else
                " — nothing to render yet. Export uses only approved frames that have active plate imagery."
              end
              span(class: "export-note") { note }
            else
              span { " — will render #{renderable} frame#{renderable == 1 ? '' : 's'} to mp4 with audio and intertitles" }
              if renderable < approved
                span(class: "export-note") { " (#{approved - renderable} other approved frame#{approved - renderable == 1 ? ' is' : 's are'} skipped — no active plate imagery)" }
              end
              if @export_state
                div(class: "export-status") do
                  span { "status: #{@export_state['state']}#{@export_state['progress'].to_f < 1 && @export_state['state'] == 'rendering' ? " #{(@export_state['progress'] * 100).round}%" : ''}" }
                  if @export_state["file"]
                    a(href: "/" + @export_state["file"].sub(%r{\Apublic/}, ""), style: "margin-left:10px") { "▶ download mp4" }
                  end
                end
              end
              form(action: "/trip/storyboard/scenes/#{@scene.id}/export", method: "post") do
                input(type: "hidden", name: "authenticity_token", value: @token)
                button(class: "btn-sm") { @export_state&.dig("file") ? "re-render mp4" : "export mp4" }
              end
            end
          end
        end

        def render_workflow_help
          details(class: "workflow-help") do
            summary { "how this editor works — frame → plate → approval" }
            ol do
              li do
                strong { "1 · Shape the scene's imagery. " }
                span { "Edit motif, elsewhere, and intertitle in the prompt & notes panel — changes autosave on blur." }
              end
              li do
                strong { "2 · Add imagery to a frame. " }
                span { "Click Generate on the frame's plate strip (or drop/click an image onto the upload tile)." }
              end
              li do
                strong { "3 · Activate the winner. " }
                span { "Click the ✓ icon on the plate you want to use." }
              end
              li do
                strong { "4 · Time it, then approve. " }
                span { "Drag frame blocks on the timeline (edges resize and snap) or edit timecodes (e.g. 1:02.003). Approve when ready — note that activating a new plate resets approval to draft." }
              end
              li do
                strong { "5 · Split at playhead. " }
                span { "Scrub the waveform and click the scissors icon in the transport bar to split a frame in two." }
              end
            end
          end
        end

        # ── Prompt & Notes Inspector ─────────────────────────────────────────

        def render_notes_panel
          current_trans = @scene.transition.to_s.strip
          preset_keys = TRANSITION_OPTIONS.map(&:first)
          is_custom_trans = current_trans.present? && !preset_keys.include?(current_trans)

          form(class: "notes-panel", action: "/trip/storyboard/scenes/#{@scene.id}", method: "post", data: { action: "focusin->triptych--storyboard-timeline#snapshot focusout->triptych--storyboard-timeline#autosubmit" }) do
            input(type: "hidden", name: "authenticity_token", value: @token)
            input(type: "hidden", name: "_method", value: "patch")
            h3 { "prompt & notes" }
            render_suggestions

            label(class: "field") do
              span(class: "field-lbl") { "intertitle" }
              textarea(
                name: "intertitle",
                class: "autogrow",
                placeholder: "Silent-film card text…",
                data: { "triptych--storyboard-timeline-target": "autogrow", action: "input->triptych--storyboard-timeline#autogrow", min_height: 64 }
              ) { @scene.intertitle.to_s }
            end

            label(class: "field") do
              span(class: "field-lbl") { "motif (feeds plate prompt)" }
              textarea(
                name: "motif",
                class: "autogrow",
                placeholder: "Visual motif, lighting, framing…",
                data: { "triptych--storyboard-timeline-target": "autogrow", action: "input->triptych--storyboard-timeline#autogrow", min_height: 112 }
              ) { @scene.motif.to_s }
            end

            label(class: "field") do
              span(class: "field-lbl") { "elsewhere (cross-realm cue)" }
              textarea(
                name: "elsewhere",
                class: "autogrow",
                placeholder: "Shared object or echo across realms…",
                data: { "triptych--storyboard-timeline-target": "autogrow", action: "input->triptych--storyboard-timeline#autogrow", min_height: 88 }
              ) { @scene.elsewhere.to_s }
            end

            div(class: "field") do
              span(class: "field-lbl") { "transition" }
              input(type: "hidden", name: "transition", value: current_trans.presence || "cut", data: { "triptych--storyboard-timeline-target": "transitionValue" })
              select(
                class: "trans-select",
                data: {
                  no_autosubmit: "true",
                  "triptych--storyboard-timeline-target": "transitionSelect",
                  action: "change->triptych--storyboard-timeline#onTransitionSelect"
                }
              ) do
                TRANSITION_OPTIONS.each do |val, label_text|
                  option(value: val, selected: !is_custom_trans && (current_trans.presence || "cut") == val) { label_text }
                end
                option(value: "__custom__", selected: is_custom_trans) { "Custom…" }
              end
              input(
                type: "text",
                class: "trans-custom",
                value: is_custom_trans ? current_trans : "",
                placeholder: "Custom transition name…",
                style: is_custom_trans ? "" : "display:none",
                data: {
                  no_autosubmit: "true",
                  "triptych--storyboard-timeline-target": "transitionCustom",
                  action: "blur->triptych--storyboard-timeline#onTransitionCustomBlur"
                }
              )
            end

            label(class: "field") do
              span(class: "field-lbl") { "motion note" }
              textarea(
                name: "motion_note",
                class: "autogrow",
                placeholder: "still first, slow push, hold…",
                data: { "triptych--storyboard-timeline-target": "autogrow", action: "input->triptych--storyboard-timeline#autogrow", min_height: 58 }
              ) { @scene.motion_note.to_s }
            end

            label(class: "field") do
              span(class: "field-lbl") { "lyric influence" }
              select(name: "lyric_influence") do
                option(value: "") { "board default (#{@board.effective_lyric_influence})" }
                Triptych::Storyboard::Board::LYRIC_INFLUENCES.each { |v| option(value: v, selected: @scene.lyric_influence == v) { v } }
              end
            end

            button(class: "btn-sm save-scene-btn") { "Save scene text" }

            composed = begin
              Triptych::Storyboard::PromptComposer.new(scene: @scene, timing: @timing).call
            rescue StandardError
              nil
            end
            if composed
              details(class: "prompt-preview") do
                summary { "outgoing prompt preview" }
                div(class: "prompt-box") do
                  p(class: "pp-label") { "prompt" }
                  pre(class: "pp-text") { composed.prompt }
                  if composed.negative_prompt.present?
                    p(class: "pp-label") { "negative prompt" }
                    pre(class: "pp-text muted") { composed.negative_prompt }
                  end
                  if composed.lyric_lines_used.any?
                    p(class: "pp-label") { "lyric lines injected (#{composed.lyric_influence})" }
                    pre(class: "pp-text muted") { composed.lyric_lines_used.join("\n") }
                  end
                end
              end
            end
          end
        end

        # ── Frame Card ───────────────────────────────────────────────────────

        def render_frame(frame, idx)
          dur_s = frame.duration_ms ? "#{(frame.duration_ms / 1000.0).round(1)}s" : "open"
          article(
            class: "frame #{frame.status}",
            data: {
              "triptych--storyboard-timeline-target": "frameCard",
              frame_id: frame.id,
              action: "click->triptych--storyboard-timeline#selectFrame"
            }
          ) do
            div(class: "frame-head") do
              div(class: "frame-title") do
                span(class: "frame-num") { "F#{idx + 1}" }
                strong { frame.name }
                span(class: "status-pill #{frame.status}") { frame.status }
              end
              span(class: "frame-span") { "#{format_timecode(frame.in_ms)} → #{frame.out_ms ? format_timecode(frame.out_ms) : 'end'} · #{dur_s}" }
            end

            # Plate strip: existing plates + square upload drop zone + generate tile
            div(class: "plates-strip") do
              composed_fallback = begin
                Triptych::Storyboard::PromptComposer.new(scene: @scene, frame: frame, timing: @timing).call.prompt
              rescue StandardError
                @scene.motif.to_s
              end
              frame.plates.each do |plate|
                active = frame.active_plate_id == plate.id
                dims = plate.width && plate.height ? "#{plate.width}×#{plate.height}" : ""
                div(class: "plate-tile #{'active' if active} #{'pending' if plate.status == 'pending'}") do
                  if plate.thumb_url_or_stream
                    button(
                      type: "button",
                      class: "plate-thumb-btn",
                      data: {
                        action: "triptych--storyboard-timeline#openPlateModal",
                        tip: "Inspect full size & edit by prompt",
                        plate_id: plate.id,
                        plate_frame_id: frame.id,
                        plate_stream_url: plate.stream_url,
                        plate_frmt: plate.frmt,
                        plate_status: plate.status,
                        plate_model: plate.model.to_s,
                        plate_aspect: plate.aspect.to_s,
                        plate_dimensions: dims,
                        plate_lyric_influence: plate.lyric_influence.to_s,
                        plate_prompt: plate.prompt.presence || composed_fallback,
                        plate_negative_prompt: plate.negative_prompt.to_s,
                        plate_active: active.to_s
                      }
                    ) do
                      img(src: plate.thumb_url_or_stream, alt: plate.name)
                    end
                  else
                    div(class: "stubart mini") { plate.status == "pending" ? "generating…" : plate.frmt }
                  end
                  div(class: "plate-meta") do
                    span { "#{plate.frmt} · #{plate.status}" }
                    unless active
                      form(action: "/trip/storyboard/plates/#{plate.id}/activate", method: "post") do
                        input(type: "hidden", name: "authenticity_token", value: @token)
                        button(class: "icon-btn tiny", data: { tip: "Activate plate" }, aria_label: "Activate plate") do
                          raw(Phlex::SGML::SafeValue.new(icon_check))
                        end
                      end
                    end
                  end
                end
              end

              # Square/portrait drop zone for file upload
              form(action: "/trip/storyboard/frames/#{frame.id}/plates", method: "post", enctype: "multipart/form-data", class: "drop-tile-form") do
                input(type: "hidden", name: "authenticity_token", value: @token)
                div(
                  class: "drop-tile",
                  data: {
                    tip: "Click or drop image to upload",
                    action: "click->triptych--storyboard-timeline#pickFile dragover->triptych--storyboard-timeline#dragOver dragleave->triptych--storyboard-timeline#dragLeave drop->triptych--storyboard-timeline#dropFile"
                  }
                ) do
                  input(type: "file", name: "image", accept: "image/*", class: "sr-file", data: { action: "change->triptych--storyboard-timeline#submitFile" })
                  raw(Phlex::SGML::SafeValue.new(icon_upload))
                  span { "Upload" }
                end
              end

              # Generate plate tile with model selector
              form(action: "/trip/storyboard/frames/#{frame.id}/generate", method: "post", class: "gen-tile-form") do
                input(type: "hidden", name: "authenticity_token", value: @token)
                button(type: "submit", class: "gen-tile-btn", data: { tip: "Generate AI plate using selected model" }) do
                  raw(Phlex::SGML::SafeValue.new(icon_sparkle))
                  span { "Generate" }
                end
                select(name: "model_slug", class: "gen-model-select", aria_label: "Generation model") do
                  Triptych::Storyboard::PlateGenerator::AVAILABLE_MODELS.each do |slug, label_text|
                    option(value: slug, selected: slug == Triptych::Storyboard::PlateGenerator::DEFAULT_MODEL) { label_text }
                  end
                end
              end
            end

            # Single-row timing (timecode), snap icons, caption, and action icons
            form(action: "/trip/storyboard/frames/#{frame.id}", method: "post", class: "frame-bar", data: { frame_form: frame.id }) do
              input(type: "hidden", name: "authenticity_token", value: @token)
              input(type: "hidden", name: "_method", value: "patch")
              input(type: "hidden", name: "snap_json", value: "")

              div(class: "tc-group") do
                label(class: "tc-wrap") do
                  span { "in" }
                  input(type: "text", name: "in_ms", class: "tc-input", value: format_timecode(frame.in_ms), placeholder: "0:00.000", inputmode: "decimal")
                end
                button(type: "submit", name: "commit", value: "snap_in_section", class: "icon-btn sm", data: { tip: "Snap In to section" }, aria_label: "Snap In to section") { "⇤S" }
                button(type: "submit", name: "commit", value: "snap_in_line", class: "icon-btn sm", data: { tip: "Snap In to lyric line" }, aria_label: "Snap In to lyric line") { "⇤L" }
              end

              div(class: "tc-group") do
                label(class: "tc-wrap") do
                  span { "out" }
                  input(type: "text", name: "out_ms", class: "tc-input", value: format_timecode(frame.out_ms), placeholder: "0:00.000", inputmode: "decimal")
                end
                button(type: "submit", name: "commit", value: "snap_out_section", class: "icon-btn sm", data: { tip: "Snap Out to section" }, aria_label: "Snap Out to section") { "S⇥" }
                button(type: "submit", name: "commit", value: "snap_out_line", class: "icon-btn sm", data: { tip: "Snap Out to lyric line" }, aria_label: "Snap Out to lyric line") { "L⇥" }
              end

              input(type: "text", name: "caption", class: "caption-input", value: frame.caption, placeholder: "Caption / intertitle…")

              div(class: "frame-actions") do
                button(type: "submit", name: "commit", value: "save", class: "icon-btn", data: { tip: "Save timing & caption" }, aria_label: "Save frame") do
                  raw(Phlex::SGML::SafeValue.new(icon_save))
                end
                button(type: "submit", name: "commit", value: "approve", class: "icon-btn approve-btn", data: { tip: "Approve frame for export & player" }, aria_label: "Approve frame") do
                  raw(Phlex::SGML::SafeValue.new(icon_check))
                end
                button(type: "submit", name: "commit", value: "retire", class: "icon-btn retire-btn", data: { tip: "Retire frame" }, aria_label: "Retire frame") do
                  raw(Phlex::SGML::SafeValue.new(icon_trash))
                end
              end
            end
          end
        end

        # ── Full-Size Plate Modal ──────────────────────────────────────────

        def render_plate_modal
          dialog(
            class: "plate-modal",
            data: {
              "triptych--storyboard-timeline-target": "plateModal",
              action: "click->triptych--storyboard-timeline#backdropCloseModal"
            }
          ) do
            div(class: "pm-shell") do
              div(class: "pm-media") do
                img(src: "", alt: "Full-size plate", data: { "triptych--storyboard-timeline-target": "modalImg" })
              end
              div(class: "pm-body") do
                div(class: "pm-head") do
                  strong(data: { "triptych--storyboard-timeline-target": "modalTitle" }) { "plate" }
                  button(type: "button", class: "icon-btn sm", data: { action: "triptych--storyboard-timeline#closePlateModal" }, aria_label: "Close modal") { "✕" }
                end
                p(class: "pm-meta", data: { "triptych--storyboard-timeline-target": "modalMeta" }) { "" }

                form(action: "#", method: "post", class: "pm-activate-form", data: { "triptych--storyboard-timeline-target": "modalActivateForm" }) do
                  input(type: "hidden", name: "authenticity_token", value: @token)
                  button(type: "submit", class: "btn-sm") { "Activate this plate" }
                end

                form(action: "#", method: "post", class: "pm-edit-form", data: { "triptych--storyboard-timeline-target": "modalEditForm" }) do
                  input(type: "hidden", name: "authenticity_token", value: @token)
                  input(type: "hidden", name: "derived_from_plate_id", value: "", data: { "triptych--storyboard-timeline-target": "modalDerived" })

                  label(class: "field") do
                    span(class: "field-lbl") { "edit / re-imagine by prompt" }
                    textarea(
                      name: "prompt_override",
                      class: "autogrow",
                      data: {
                        "triptych--storyboard-timeline-target": "modalEditPrompt autogrow",
                        action: "input->triptych--storyboard-timeline#autogrow",
                        min_height: 110
                      }
                    ) { "" }
                  end

                  div(class: "pm-neg") do
                    span(class: "field-lbl") { "negative prompt" }
                    p(class: "pm-neg-text", data: { "triptych--storyboard-timeline-target": "modalNeg" }) { "" }
                  end

                  label(class: "field") do
                    span(class: "field-lbl") { "model" }
                    select(name: "model_slug", data: { "triptych--storyboard-timeline-target": "modalModel" }) do
                      Triptych::Storyboard::PlateGenerator::AVAILABLE_MODELS.each do |slug, label_text|
                        option(value: slug, selected: slug == Triptych::Storyboard::PlateGenerator::DEFAULT_MODEL) { label_text }
                      end
                    end
                  end

                  button(type: "submit", class: "btn-sm pm-gen-btn") { "Generate variation from prompt" }
                end
              end
            end
          end
        end

        # ── Inline SVG Icons (14–16px, crisp stroke) ─────────────────────────

        def icon_play
          '<svg width="14" height="14" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><polygon points="6 4 20 12 6 20 6 4"/></svg>'
        end

        def icon_lines
          '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><line x1="4" y1="7" x2="20" y2="7"/><line x1="4" y1="12" x2="15" y2="12"/><line x1="4" y1="17" x2="18" y2="17"/></svg>'
        end

        def icon_beats
          '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><line x1="5" y1="8" x2="5" y2="16"/><line x1="10" y1="4" x2="10" y2="20"/><line x1="15" y1="7" x2="15" y2="17"/><line x1="20" y1="10" x2="20" y2="14"/></svg>'
        end

        def icon_scissors
          '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="6" cy="6" r="3"/><circle cx="6" cy="18" r="3"/><line x1="20" y1="4" x2="8.12" y2="15.88"/><line x1="14.47" y1="14.48" x2="20" y2="20"/><line x1="8.12" y1="8.12" x2="12" y2="12"/></svg>'
        end

        def icon_upload
          '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><polyline points="17 8 12 3 7 8"/><line x1="12" y1="3" x2="12" y2="15"/></svg>'
        end

        def icon_sparkle
          '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 3l1.9 5.8L20 10.7l-5.1 3.7L16.8 20 12 16.5 7.2 20l1.9-5.6L4 10.7l6.1-1.9z"/></svg>'
        end

        def icon_save
          '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M19 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h11l5 5v11a2 2 0 0 1-2 2z"/><polyline points="17 21 17 13 7 13 7 21"/><polyline points="7 3 7 8 15 8"/></svg>'
        end

        def icon_check
          '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><polyline points="20 6 9 17 4 12"/></svg>'
        end

        def icon_trash
          '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><polyline points="3 6 5 6 21 6"/><path d="M19 6l-1 14a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2L5 6"/><path d="M10 11v6"/><path d="M14 11v6"/></svg>'
        end

        # ── Stylesheet ───────────────────────────────────────────────────────

        def css
          base = <<~CSS
            *,*::before,*::after{box-sizing:border-box}
            body{margin:0;background:var(--cyc-black,#140d09);color:var(--cyc-white,#f4e8d1);font-family:var(--font-mono,'Courier Prime',monospace);font-size:13px;line-height:1.45}
            a{color:var(--rose-light,#d9a05b);text-decoration:none}
            a:hover{color:var(--amber,#ffb45e)}

            /* Header: left = back + title, far right = 3 realm links */
            .topbar{display:flex;align-items:center;justify-content:space-between;gap:16px;padding:14px 24px;border-bottom:1px solid var(--cobalt,#6e351a);flex-wrap:wrap}
            .head-left{display:flex;align-items:baseline;gap:14px}
            .back-board{font-size:.75rem;text-transform:uppercase;letter-spacing:.1em;padding:4px 9px;border:1px solid var(--cobalt,#6e351a);border-radius:4px}
            .back-board:hover{border-color:var(--amber,#ffb45e)}
            h1{font-family:var(--font-display,'Cinzel Decorative',serif);font-size:1.3rem;margin:0;letter-spacing:.04em}
            .realm-nav{display:flex;align-items:center;gap:6px;margin-left:auto}
            .realm-pill{font-size:.7rem;text-transform:uppercase;letter-spacing:.1em;padding:5px 11px;border:1px solid var(--cobalt-deep,#3d1e10);border-radius:4px;opacity:.75;transition:all 150ms ease}
            .realm-pill:hover{opacity:1;border-color:var(--cobalt,#6e351a)}
            .realm-pill.on{opacity:1;color:var(--amber,#ff6b2b);border-color:var(--amber,#ff6b2b);background:rgba(255,107,43,.08)}

            .notice{margin:10px 24px 0;padding:8px 12px;border:1px solid rgba(255,180,94,.35);background:rgba(255,180,94,.06);color:var(--amber,#ffb45e);border-radius:4px;font-size:.78rem}
            .timing-warning{margin:10px 24px 0;padding:10px 14px;border:1px solid var(--amber,#ff6b2b);color:var(--amber,#ff6b2b);border-radius:4px}

            /* Board contact sheet */
            .board-wrap,.scene-wrap{padding:16px 24px 40px}
            .board-meta{display:flex;align-items:baseline;gap:18px;flex-wrap:wrap}
            .board-meta h2{margin:0;font-size:1rem}
            .coverage{font-size:.75rem;opacity:.7}
            .grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(170px,1fr));gap:14px;margin-top:16px}
            .card{border:1px solid var(--cobalt,#6e351a);border-radius:6px;padding:10px;display:block;color:inherit;background:var(--cyc-black-2,#1f140e)}
            .card:hover{border-color:var(--rose-light,#d9a05b)}
            .card img{width:100%;aspect-ratio:9/16;object-fit:cover;border-radius:3px;background:var(--cyc-black,#140d09)}
            .stubart{aspect-ratio:9/16;display:flex;align-items:center;justify-content:center;text-align:center;padding:12px;color:var(--rose-light,#d9a05b);background:var(--cyc-black,#140d09);font-style:italic;font-size:.76rem;border-radius:3px}
            .stubart.mini{font-size:.65rem;padding:6px}
            .card strong,.card small{display:block;margin-top:7px}
            .card small{opacity:.65;font-size:.7rem}
            .card.approved{border-color:#9be29b}
            .card.stub{opacity:.78}
            .sequence{margin:14px 0}
            .sequence h3{font-size:.72rem;text-transform:uppercase;letter-spacing:.1em;margin:0 0 6px}
            .seqstrip{display:flex;height:40px;border:1px solid var(--cobalt,#6e351a);border-radius:4px;overflow:hidden}
            .seqblock{display:flex;align-items:center;justify-content:center;overflow:hidden;border-right:1px solid var(--cyc-black,#140d09);font-size:.62rem;color:inherit;background:var(--cyc-black-2,#1f140e)}
            .seqblock.approved{background:rgba(155,226,155,.16)}
            .seqblock.draft{background:rgba(255,180,94,.08)}
            .seqblock.missing{opacity:.4}
            .batch-panel{border:1px solid var(--cobalt,#6e351a);border-radius:6px;padding:10px 14px;margin:14px 0;font-size:.8rem;display:flex;align-items:center;gap:10px;flex-wrap:wrap}
            .batch-panel form{display:inline}
            .batch-panel .hint{opacity:.7}

            /* Scene Mode Tabs */
            .scene-tabs{display:flex;align-items:center;justify-content:space-between;gap:14px;border-bottom:1px solid var(--cobalt-deep,#3d1e10);margin-bottom:14px;padding-bottom:0;flex-wrap:wrap}
            .tab-group{display:flex;gap:4px}
            .tab{padding:8px 14px;font-size:.75rem;text-transform:uppercase;letter-spacing:.1em;border-bottom:2px solid transparent;opacity:.65}
            .tab:hover{opacity:.95}
            .tab.active{opacity:1;color:var(--amber,#ffb45e);border-bottom-color:var(--amber,#ffb45e)}
            .tab-meta{display:flex;align-items:center;gap:8px;padding-bottom:6px;flex-wrap:wrap}
            .badge{font-size:.64rem;letter-spacing:.1em;padding:3px 8px;border:1px solid;border-radius:4px}
            .badge.measured{color:#9be29b;border-color:#9be29b}
            .badge.estimated{color:var(--amber,#ff6b2b);border-color:var(--amber,#ff6b2b)}
            .badge.none{color:#999;border-color:#555}
            .lintflag{font-size:.66rem;color:var(--amber,#ffb45e);padding:2px 7px;border:1px solid rgba(255,180,94,.3);border-radius:4px}
            .lintchip{color:var(--amber,#ffb45e)}

            /* Visual Timeline */
            .timeline{background:var(--cyc-black-2,#1f140e);border:1px solid var(--cobalt,#6e351a);border-radius:6px;padding:10px 12px;margin-bottom:18px}
            .tl-wave{position:relative;height:78px;background:var(--cyc-black,#140d09);cursor:crosshair;overflow:hidden;border-radius:4px}
            .tl-wave img{width:100%;height:100%;display:block;opacity:.82}
            .tl-frames-track{position:relative;height:40px;margin-top:4px;background:rgba(0,0,0,.28);border-radius:4px;overflow:hidden}
            .tl-frame{position:absolute;top:2px;bottom:2px;display:flex;align-items:center;gap:6px;padding:0 8px;border:1px solid var(--amber,#ffb45e);background:rgba(255,180,94,.16);border-radius:4px;cursor:grab;overflow:hidden;user-select:none;transition:background 150ms ease}
            .tl-frame:hover{background:rgba(255,180,94,.26)}
            .tl-frame.selected{box-shadow:0 0 0 1px var(--cyc-white,#f4e8d1);background:rgba(255,180,94,.28)}
            .tl-frame.approved{border-color:#9be29b;background:rgba(155,226,155,.18)}
            .tl-frame.approved:hover,.tl-frame.approved.selected{background:rgba(155,226,155,.28)}
            .tl-thumb{height:28px;width:18px;object-fit:cover;border-radius:2px;flex-shrink:0}
            .tl-label{font-size:.66rem;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;font-variant-numeric:tabular-nums}
            .tl-edge{position:absolute;top:0;bottom:0;width:8px;cursor:ew-resize}
            .tl-edge.l{left:0;border-left:2px solid rgba(255,255,255,.35)}
            .tl-edge.r{right:0;border-right:2px solid rgba(255,255,255,.35)}
            .tl-playhead{position:absolute;top:0;bottom:0;width:2px;background:var(--cyc-white,#f4e8d1);left:0;pointer-events:none;z-index:4}
            .tl-playhead.track{opacity:.7}
            .tl-row{position:relative;height:20px;margin-top:3px;font-size:.62rem}
            .tl-section{position:absolute;top:0;height:100%;border-left:1px solid var(--cobalt,#6e351a);padding-left:4px;opacity:.82;overflow:hidden;white-space:nowrap;color:var(--rose-light,#d9a05b);line-height:20px}
            .tl-section.est{border-left-style:dashed;opacity:.55}
            .tl-line{position:absolute;top:5px;height:8px;background:var(--rose-light,#d9a05b);opacity:.45;border-radius:2px}
            .tl-beat{position:absolute;top:2px;width:1px;height:16px;background:var(--amber,#ff6b2b);opacity:.38}
            .tl-transport{display:flex;align-items:center;gap:12px;margin-top:8px;padding-top:8px;border-top:1px solid var(--cobalt-deep,#3d1e10);flex-wrap:wrap}
            .clock-readout{font-size:.8rem;font-variant-numeric:tabular-nums;min-width:130px}
            .clock-total{opacity:.55}
            .tl-tools{display:flex;align-items:center;gap:6px}
            .inline-split-form{display:inline-flex;margin:0}
            .tl-hint{font-size:.64rem;opacity:.55;margin-left:auto}

            /* Icon buttons & CSS popovers (data-tip) */
            .icon-btn{position:relative;display:inline-flex;align-items:center;justify-content:center;gap:4px;height:30px;min-width:30px;padding:0 8px;background:var(--cyc-black,#140d09);color:var(--cyc-white,#f4e8d1);border:1px solid var(--cobalt,#6e351a);border-radius:5px;cursor:pointer;font-family:inherit;font-size:.7rem;transition:border-color 140ms ease,color 140ms ease,background 140ms ease}
            .icon-btn:hover,.icon-btn:focus-visible{border-color:var(--amber,#ffb45e);color:var(--amber,#ffb45e);outline:none}
            .icon-btn.active{border-color:var(--amber,#ffb45e);color:var(--amber,#ffb45e);background:rgba(255,180,94,.12)}
            .icon-btn.sm{height:28px;min-width:28px;padding:0 6px;font-size:.64rem}
            .icon-btn.tiny{height:22px;min-width:22px;padding:0 5px}
            .icon-btn.approve-btn{color:#9be29b}
            .icon-btn.approve-btn:hover{border-color:#9be29b;background:rgba(155,226,155,.12)}
            .icon-btn.retire-btn:hover{border-color:#e06c75;color:#e06c75}
            .key-tag{font-size:.64rem;font-weight:700;opacity:.85}
            [data-tip]{position:relative}
            [data-tip]:hover::after,[data-tip]:focus-visible::after{content:attr(data-tip);position:absolute;bottom:calc(100% + 6px);left:50%;transform:translateX(-50%);white-space:nowrap;background:#0a0706;color:var(--cyc-white,#f4e8d1);border:1px solid var(--cobalt,#6e351a);padding:4px 8px;border-radius:4px;font-size:.66rem;letter-spacing:.02em;pointer-events:none;z-index:50;box-shadow:0 4px 12px rgba(0,0,0,.5)}

            /* 3-Column Editor Workspace */
            .editor-grid{display:grid;grid-template-columns:1fr 340px 260px;gap:20px;align-items:start}

            /* Workflow help */
            .workflow-help{border:1px dashed var(--cobalt,#6e351a);border-radius:6px;padding:9px 13px;margin-bottom:14px;font-size:.78rem}
            .workflow-help summary{cursor:pointer;color:var(--amber,#ff6b2b);text-transform:uppercase;font-size:.68rem;letter-spacing:.1em}
            .workflow-help ol{margin:8px 0 2px;padding-left:18px}
            .workflow-help li{margin-bottom:6px;line-height:1.45}
            .workflow-help strong{color:var(--amber,#ff6b2b)}

            /* Frame Cards */
            .frame{background:var(--cyc-black-2,#1f140e);border:1px solid var(--cobalt,#6e351a);border-radius:6px;padding:12px 14px;margin-bottom:14px;transition:border-color 140ms ease}
            .frame.selected{border-color:var(--amber,#ffb45e)}
            .frame.approved{border-color:#9be29b}
            .frame-head{display:flex;align-items:center;justify-content:space-between;gap:10px;margin-bottom:10px;flex-wrap:wrap}
            .frame-title{display:flex;align-items:center;gap:8px}
            .frame-num{font-size:.68rem;padding:2px 6px;background:rgba(255,180,94,.12);color:var(--amber,#ffb45e);border-radius:3px}
            .status-pill{font-size:.62rem;text-transform:uppercase;letter-spacing:.08em;padding:2px 6px;border-radius:3px;border:1px solid var(--cobalt-deep,#3d1e10);opacity:.8}
            .status-pill.approved{color:#9be29b;border-color:#9be29b;opacity:1}
            .frame-span{font-size:.72rem;opacity:.7;font-variant-numeric:tabular-nums}

            /* Plate strip + Square drop zone + Generate tile */
            .plates-strip{display:flex;flex-wrap:wrap;gap:10px;margin-bottom:12px;align-items:stretch}
            .plate-tile{width:92px;border:1px solid var(--cobalt-deep,#3d1e10);border-radius:5px;padding:5px;background:var(--cyc-black,#140d09);display:flex;flex-direction:column;gap:5px}
            .plate-tile.active{border-color:var(--amber,#ffb45e);box-shadow:0 0 0 1px rgba(255,180,94,.25)}
            .plate-tile.pending{opacity:.7}
            .plate-tile img{width:100%;aspect-ratio:9/16;object-fit:cover;border-radius:3px}
            .plate-meta{display:flex;align-items:center;justify-content:space-between;gap:4px;font-size:.6rem;opacity:.85}
            .plate-meta form{margin:0}
            .drop-tile-form,.gen-tile-form{margin:0;display:flex;flex-direction:column;gap:4px;width:92px}
            .drop-tile,.gen-tile-btn{width:92px;min-height:118px;border:1px dashed var(--cobalt,#6e351a);border-radius:5px;background:rgba(0,0,0,.2);color:var(--rose-light,#d9a05b);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:6px;cursor:pointer;font-size:.66rem;text-transform:uppercase;letter-spacing:.06em;font-family:inherit;transition:border-color 140ms ease,color 140ms ease,background 140ms ease}
            .gen-tile-btn{min-height:92px}
            .gen-model-select{width:92px;height:22px;background:var(--cyc-black,#140d09);color:var(--cyc-white,#f4e8d1);border:1px solid var(--cobalt,#6e351a);border-radius:4px;font-family:inherit;font-size:.58rem;padding:0 4px}
            .drop-tile:hover,.drop-tile.dragover,.gen-tile-btn:hover{border-color:var(--amber,#ffb45e);color:var(--amber,#ffb45e);background:rgba(255,180,94,.07)}
            .plate-thumb-btn{padding:0;margin:0;border:none;background:transparent;cursor:zoom-in;display:block;width:100%}
            .plate-thumb-btn img{display:block;width:100%;aspect-ratio:9/16;object-fit:cover;border-radius:3px}
            .sr-file{position:absolute;width:1px;height:1px;opacity:0;pointer-events:none}

            /* Outgoing Prompt Preview */
            .prompt-preview{margin-top:12px;border-top:1px solid var(--cobalt-deep,#3d1e10);padding-top:10px}
            .prompt-preview summary{cursor:pointer;font-size:.66rem;text-transform:uppercase;letter-spacing:.1em;color:var(--rose-light,#d9a05b)}
            .prompt-preview summary:hover{color:var(--amber,#ffb45e)}
            .prompt-box{margin-top:8px;background:var(--cyc-black,#140d09);border:1px solid var(--cobalt-deep,#3d1e10);border-radius:5px;padding:8px 10px}
            .pp-label{font-size:.58rem;text-transform:uppercase;letter-spacing:.08em;opacity:.55;margin:6px 0 2px}
            .pp-label:first-child{margin-top:0}
            .pp-text{margin:0;white-space:pre-wrap;word-break:break-word;font-family:inherit;font-size:.7rem;line-height:1.45;color:var(--cyc-white,#f4e8d1)}
            .pp-text.muted{opacity:.7;font-size:.66rem}

            /* Full-size Plate Modal */
            .plate-modal{border:1px solid var(--cobalt,#6e351a);border-radius:8px;background:var(--cyc-black-2,#1f140e);color:var(--cyc-white,#f4e8d1);padding:0;max-width:1100px;width:94vw;max-height:92vh;box-shadow:0 24px 64px rgba(0,0,0,.75)}
            .plate-modal::backdrop{background:rgba(6,4,3,.82);backdrop-filter:blur(4px)}
            .pm-shell{display:grid;grid-template-columns:minmax(0,1fr) 300px;gap:0;max-height:92vh}
            .pm-media{background:var(--cyc-black,#140d09);padding:14px;display:flex;align-items:center;justify-content:center;border-right:1px solid var(--cobalt-deep,#3d1e10);min-height:0}
            .pm-media img{max-width:100%;max-height:86vh;width:auto;height:auto;object-fit:contain;border-radius:4px}
            .pm-body{padding:16px 18px;display:flex;flex-direction:column;gap:10px;overflow-y:auto;min-height:0;scrollbar-width:none}
            .pm-body::-webkit-scrollbar{display:none}
            .pm-head{display:flex;align-items:center;justify-content:space-between;gap:12px}
            .pm-head strong{text-transform:uppercase;font-size:.76rem;letter-spacing:.1em;color:var(--amber,#ffb45e)}
            .pm-meta{margin:0;font-size:.68rem;opacity:.75;line-height:1.4}
            .pm-activate-form{margin:0}
            .pm-edit-form{display:flex;flex-direction:column;gap:8px;margin-top:4px;padding-top:10px;border-top:1px solid var(--cobalt-deep,#3d1e10)}
            .pm-edit-form textarea,.pm-edit-form select{width:100%;background:var(--cyc-black,#140d09);color:var(--cyc-white,#f4e8d1);border:1px solid var(--cobalt,#6e351a);border-radius:5px;padding:8px 10px;font-family:inherit;font-size:.76rem;line-height:1.45}
            .pm-edit-form textarea.autogrow{overflow:hidden;resize:none;padding-bottom:16px}
            .pm-neg-text{margin:0;font-size:.66rem;opacity:.65;line-height:1.4}
            .pm-gen-btn{align-self:flex-start}
            @media(max-width:720px){.pm-shell{grid-template-columns:1fr}.pm-media{border-right:none;border-bottom:1px solid var(--cobalt-deep,#3d1e10)}}

            /* Single-row Frame Control Bar */
            .frame-bar{display:flex;align-items:center;gap:8px;flex-wrap:wrap;padding-top:10px;border-top:1px solid var(--cobalt-deep,#3d1e10)}
            .tc-group{display:inline-flex;align-items:center;gap:3px}
            .tc-wrap{display:inline-flex;align-items:center;gap:5px;background:var(--cyc-black,#140d09);border:1px solid var(--cobalt,#6e351a);border-radius:5px;padding:0 7px;height:28px}
            .tc-wrap span{font-size:.6rem;text-transform:uppercase;opacity:.55}
            .tc-input{width:76px;background:transparent;border:none;color:var(--cyc-white,#f4e8d1);font-family:inherit;font-size:.74rem;font-variant-numeric:tabular-nums;padding:0;margin:0}
            .tc-input:focus{outline:none;color:var(--amber,#ffb45e)}
            .caption-input{flex:1 1 160px;height:28px;background:var(--cyc-black,#140d09);border:1px solid var(--cobalt,#6e351a);border-radius:5px;color:var(--cyc-white,#f4e8d1);font-family:inherit;font-size:.75rem;padding:0 9px}
            .caption-input:focus{outline:none;border-color:var(--amber,#ffb45e)}
            .frame-actions{display:inline-flex;align-items:center;gap:4px;margin-left:auto}

            .frames-footer{margin:6px 0 12px}
            .btn-sm,.btn-ghost{background:var(--cyc-black-2,#1f140e);color:var(--amber,#ffb45e);border:1px solid var(--cobalt,#6e351a);border-radius:5px;padding:6px 12px;font-family:inherit;font-size:.74rem;cursor:pointer}
            .btn-ghost{color:var(--rose-light,#d9a05b);background:transparent}
            .btn-sm:hover,.btn-ghost:hover{border-color:var(--amber,#ffb45e);color:var(--amber,#ffb45e)}

            .export-panel{border:1px solid var(--cobalt,#6e351a);border-radius:6px;padding:12px 14px;margin-top:12px;font-size:.8rem;background:var(--cyc-black-2,#1f140e)}
            .export-note{opacity:.72}
            .export-status{margin:8px 0}

            /* Prompt & Notes Inspector (no visible scrollbars, auto-growing textboxes) */
            .notes-panel{background:var(--cyc-black-2,#1f140e);border:1px solid var(--cobalt,#6e351a);border-radius:6px;padding:14px}
            .notes-panel h3{margin:0 0 12px;font-size:.74rem;text-transform:uppercase;letter-spacing:.12em;opacity:.85}
            .field{display:block;margin-bottom:12px}
            .field-lbl{display:block;opacity:.68;text-transform:uppercase;font-size:.62rem;letter-spacing:.1em;margin-bottom:4px}
            .notes-panel textarea,.notes-panel select,.notes-panel input[type=text]{width:100%;background:var(--cyc-black,#140d09);color:var(--cyc-white,#f4e8d1);border:1px solid var(--cobalt,#6e351a);border-radius:5px;padding:9px 10px;font-family:inherit;font-size:.78rem;line-height:1.5}
            .notes-panel textarea.autogrow{overflow:hidden;resize:none;padding-bottom:18px}
            .notes-panel textarea:focus,.notes-panel select:focus,.notes-panel input[type=text]:focus{outline:none;border-color:var(--amber,#ffb45e)}
            .trans-custom{margin-top:6px}
            .save-scene-btn{width:100%;margin-top:4px}
            .suggestions{font-size:.68rem;opacity:.8;border:1px dashed var(--cobalt,#6e351a);border-radius:5px;padding:8px 10px;margin-bottom:12px}
            .suggestions strong{font-size:.6rem;text-transform:uppercase;letter-spacing:.1em;display:block;margin-bottom:3px}
            .suggestions p{margin:3px 0}

            /* Lyrics Rail (scrollbar hidden) */
            .lyrics-rail{background:var(--cyc-black-2,#1f140e);border:1px solid var(--cobalt,#6e351a);border-radius:6px;padding:14px}
            .lyrics-rail h3{margin:0 0 8px;font-size:.74rem;text-transform:uppercase;letter-spacing:.12em;opacity:.85}
            .rail-note{font-size:.65rem;opacity:.62;font-style:italic;margin:0 0 8px}
            .lyrics-list{max-height:68vh;overflow-y:auto;scrollbar-width:none;-ms-overflow-style:none}
            .lyrics-list::-webkit-scrollbar{display:none}
            .lyric-line{display:flex;gap:8px;font-size:.72rem;padding:4px 6px;border-radius:4px;cursor:pointer;line-height:1.45}
            .lyric-line:hover{background:rgba(255,180,94,.08)}
            .lyric-line.active{background:rgba(255,180,94,.18);color:var(--amber,#ffb45e)}
            .lyric-line .lt{opacity:.5;min-width:34px;font-variant-numeric:tabular-nums}

            /* Elsewhere 3-realm comparison */
            .triptych-cols{display:grid;grid-template-columns:repeat(3,1fr);gap:14px;margin-top:12px}
            .triptych-col{background:var(--cyc-black-2,#1f140e);border:1px solid var(--cobalt,#6e351a);border-radius:6px;padding:12px}
            .triptych-col h3{margin:0 0 8px;font-size:.74rem;text-transform:uppercase;letter-spacing:.1em}
            .colframes{position:relative;height:110px;background:var(--cyc-black,#140d09);overflow:hidden;border-radius:4px}
            .colframe{position:absolute;top:0;height:100%;overflow:hidden;border-left:1px solid var(--amber,#ff6b2b)}
            .colframe img{height:100%;width:100%;object-fit:cover}
            .colframe span{font-size:.58rem;font-style:italic;padding:4px;display:block}
            .colframe.approved{border-left-color:#9be29b}
            .colnotes{margin-top:10px}
            .colnotes label{display:block;margin-bottom:8px}
            .colnotes span{display:block;font-size:.62rem;text-transform:uppercase;opacity:.65;margin-bottom:3px}
            .colnotes textarea{width:100%;background:var(--cyc-black,#140d09);color:var(--cyc-white,#f4e8d1);border:1px solid var(--cobalt,#6e351a);border-radius:5px;padding:7px 9px;font-family:inherit;font-size:.72rem;overflow:hidden;resize:none}
            .lint{margin-top:8px;font-size:.64rem;color:var(--amber,#ffb45e)}
            .lint p{margin:3px 0}

            @media(max-width:1100px){
              .editor-grid{grid-template-columns:1fr}
              .triptych-cols{grid-template-columns:1fr}
            }
          CSS
          styleset ? "#{styleset.root_css}\n#{base}" : base
        end
      end
    end
  end
end
