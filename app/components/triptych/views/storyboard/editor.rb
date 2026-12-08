# frozen_string_literal: true

module Triptych
  module Views
    module Storyboard
      # Board contact sheet + Scene editor (S1). Server forms are the source of
      # truth; the timeline is progressively enhanced by storyboard_timeline.
      class Editor < Triptych::ApplicationComponent
        STYLESET_KEYS = {
          "meantime" => "meantime",
          "blind_love_atheist" => "blind_love",
          "entropy_and_atrophy" => "entropy"
        }.freeze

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
              title { "Storyboard — #{@board.name}" }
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
              header do
                div(class: "headrow") do
                  a(href: "/trip/radio") { "← wireless" }
                  h1 { "Storyboard / #{@board.name}" }
                  span(class: "key-art-ref") { "" }
                end
                nav { Triptych::Storyboard::Board::REALMS.each { |r| a(class: r == @board.realm ? "on" : "", href: "/trip/storyboard/#{r}") { r.tr("_", " ") } } }
              end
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

        # ── Board contact sheet ──────────────────────────────────────────────

        def render_board
          return render_shuffle if @shuffle

          section do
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
          "#{approved}/#{scenes.size} scenes with approved frames · #{have_audio}/#{scenes.size} songs in soundtrack lane"
        end

        # SB-405: shuffle-5 stress test — any five scenes in a realm must
        # remain intelligible and non-linear. Purely a review surface.
        def render_shuffle
          five = @board.scenes.to_a.shuffle(random: Random.new(@shuffle.to_i)).first(5)
          section do
            div(class: "scenerow") do
              a(href: "/trip/storyboard/#{@board.realm}") { "← board" }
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
    span { " #{@batch[:missing]} missing · #{@batch[:pending]} generating · canary: #{@batch[:canary_state]}#{@batch[:unlocked] ? ' · batch unlocked' : ''}" }
    if @batch[:canary_state] == "not_started"
      form(action: "/trip/storyboard/boards/#{@board.id}/canary", method: "post") do
        input(type: "hidden", name: "authenticity_token", value: @token)
        button { "generate canary plate" }
      end
    end
    if @batch[:unlocked] && @batch[:missing].positive?
      form(action: "/trip/storyboard/boards/#{@board.id}/batch", method: "post") do
        input(type: "hidden", name: "authenticity_token", value: @token)
        button { "generate missing batch (#{@batch[:missing]})" }
      end
    end
    if @batch[:canary_plate]&.ready? && !@batch[:unlocked]
      span(class: "hint") { " approve the canary frame to unlock batch generation" }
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

        # ── Scene editor ─────────────────────────────────────────────────────

        def render_scene
          return render_triptych_row if @triptych

          section(class: "scene", data: { controller: "triptych--storyboard-timeline", "triptych--storyboard-timeline-audio-url-value": @item&.stream_url.to_s, "triptych--storyboard-timeline-pending-value": scene_has_pending? || @export_state&.dig("state") == "rendering" }) do
            div(class: "scenerow") do
              a(href: "/trip/storyboard/#{@board.realm}") { "← board" }
              h2 { @scene.name }
              render_quality_badge
              Triptych::Storyboard::RhymeLint.for_scene(@scene).each do |w|
                span(class: "lintflag", title: w.rule) { "⚠ #{w.message}" }
              end
              a(class: "triptych-link", href: "/trip/storyboard/#{@board.realm}/#{@scene.song_key}?view=triptych") { "⇄ elsewhere row" }
            end
            render_timeline
            div(class: "editor") do
              div(class: "frames-col") do
                render_workflow_help
                @scene.frames.select { |f| f.status != "retired" }.each { |f| render_frame(f) }
                form(action: "/trip/storyboard/scenes/#{@scene.id}/draft_structure", method: "post") do
                  input(type: "hidden", name: "authenticity_token", value: @token)
                  button(class: "struct") { "Draft from structure (replaces draft frames)" }
                end
                render_export_panel
              end
              render_notes_panel
              render_lyrics_rail
            end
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

        def render_timeline
          return unless @item && @timing&.duration_ms.to_i.positive?
          duration = @timing.duration_ms
          snap_json = JSON.generate(@timing.snap_targets)
          div(class: "timeline", data: { "triptych--storyboard-timeline-target": "lane", duration_ms: duration, snap_targets: snap_json }) do
            div(class: "tl-wave", data: { "triptych--storyboard-timeline-target": "scrubber", action: "click->triptych--storyboard-timeline#scrub" }) do
              img(src: @waveform_url, alt: "waveform", draggable: false) if @waveform_url
              @scene.frames.select { |f| f.status != "retired" && f.in_ms && f.out_ms }.each do |f|
                left = (f.in_ms.to_f / duration * 100).round(3)
                width = ((f.out_ms - f.in_ms).to_f / duration * 100).round(3)
                div(class: "tl-frame #{f.status}", style: "left:#{left}%;width:#{width}%", title: "#{f.name} #{f.in_ms}–#{f.out_ms} — drag to move, edges to resize",
                    data: { frame_id: f.id, in_ms: f.in_ms, out_ms: f.out_ms, action: "pointerdown->triptych--storyboard-timeline#startDrag" }) do
                  div(class: "tl-edge l", data: { edge: "left" }) { "" }
                  div(class: "tl-edge r", data: { edge: "right" }) { "" }
                end
              end
              div(class: "tl-playhead", data: { "triptych--storyboard-timeline-target": "playhead" }) { "" }
            end
            render_section_row(duration)
            render_lines_row(duration)
            render_beats_row(duration)
            div(class: "tl-transport") do
              button(type: "button", data: { action: "triptych--storyboard-timeline#toggle" }) { "play / pause" }
              span(data: { "triptych--storyboard-timeline-target": "clock" }) { "0:00" }
              button(type: "button", class: "layerbtn", data: { action: "triptych--storyboard-timeline#toggleLines" }) { "L lines" }
              button(type: "button", class: "layerbtn", data: { action: "triptych--storyboard-timeline#toggleBeats" }) { "B beats" }
              span(class: "tl-hint") { "space play · ←/→ seek · L/B layers · drag frames to move, edges to resize (snap: sections/lines, +beats when visible)" }
            end
          end
        end

        def render_section_row(duration)
          return if @timing.sections.empty?
          div(class: "tl-row sections") do
            @timing.sections.each do |sec|
              left = (sec["start_ms"].to_f / duration * 100).round(3)
              width = ((sec["end_ms"] - sec["start_ms"]).to_f / duration * 100).round(3)
              div(class: "tl-section#{' est' if sec['estimated']}", style: "left:#{left}%;width:#{width}%", title: "#{sec['label']} #{sec['start_ms']}–#{sec['end_ms']}") { sec["label"].to_s[0, 18] }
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

        def render_lyrics_rail
          return unless @timing&.lines&.any?
          div(class: "lyrics-rail") do
            h3 { "lyrics reference" }
            if @timing.estimated?
              p(class: "rail-note") { "estimated alignment — distributed from lyric sheet structure, not measured" }
            end
            p(class: "rail-note") { "reference only — lyric content enters prompts only via lyric influence settings" }
            @timing.lines.each do |line|
              div(class: "lyric-line", data: { ms: line["start_ms"], start_ms: line["start_ms"], end_ms: line["end_ms"], "triptych--storyboard-timeline-target": "lyricLine", action: "click->triptych--storyboard-timeline#seek" }) do
                span(class: "lt") { format_ms(line["start_ms"]) }
                span(class: "lx") { line["text"].to_s }
              end
            end
          end
        end

        def format_ms(ms)
          total = ms.to_i / 1000
          "#{total / 60}:#{(total % 60).to_s.rjust(2, '0')}"
        end

        # SB-307: heuristic transition/motion suggestions from measured
        # structure. Visible suggestions only — never auto-applied.
        def render_suggestions
          return unless @timing&.sections&.any?
          kinds = @timing.sections.map { |sec| sec["label"].to_s.downcase }
          hints = []
          hints << "vocal sections present — consider holds/slow push-ins over lyric lines" if kinds.any? { |k| k =~ /verse|chorus|hook/ }
          hints << "instrumental passages — candidates for cuts, pans, or elsewhere dips" if kinds.any? { |k| k =~ /intro|outro|instrumental|bridge|break/ }
          return if hints.empty?
          div(class: "suggestions") do
            strong { "suggestions" }
            hints.each { |h| p { h } }
          end
        end

        # ── Elsewhere triptych row (SB-400/401/402) ────────────────────────
        # Same song in all three realms. Columns are proportionally aligned:
        # frame blocks are percent-positioned against each realm's own
        # duration, and the shared playhead is the active audio's percent —
        # honest proportional alignment when rendition durations differ.
        def render_triptych_row
          audio = @triptych.find { |c| c[:item]&.stream_url.present? }
          section(class: "scene triptych-row", data: { controller: "triptych--storyboard-timeline", "triptych--storyboard-timeline-audio-url-value": audio ? audio[:item].stream_url.to_s : "", "triptych--storyboard-timeline-pending-value": false }) do
            div(class: "scenerow") do
              a(href: "/trip/storyboard/#{@board.realm}/#{@scene.song_key}") { "← scene" }
              h2 { "#{@scene.name} — elsewhere" }
              span(class: "rail-note") { "proportional alignment across renditions; playhead follows #{audio ? audio[:board].realm.tr('_', ' ') : 'no audio'}" }
            end
            ref_duration = audio ? audio[:timing].duration_ms.to_i : 0
            div(class: "timeline", data: { "triptych--storyboard-timeline-target": "lane", duration_ms: ref_duration, snap_targets: "[]" }) do
              div(class: "tl-wave", data: { "triptych--storyboard-timeline-target": "scrubber", action: "click->triptych--storyboard-timeline#scrub" }) do
                div(class: "tl-playhead", data: { "triptych--storyboard-timeline-target": "playhead" }) { "" }
              end
              div(class: "tl-transport") do
                button(type: "button", data: { action: "triptych--storyboard-timeline#toggle" }) { "play / pause" }
                span(data: { "triptych--storyboard-timeline-target": "clock" }) { "0:00" }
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
                textarea(name: "elsewhere", rows: 3) { scene.elsewhere.to_s }
              end
              label do
                span { "motif" }
                textarea(name: "motif", rows: 2) { scene.motif.to_s }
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

        # SB-501: sequence projection of the board over the lane's current
        # order — never stored, recomputed per render. Blocks jump to editors.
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

        # Export renders only APPROVED frames with images into the mp4 —
        # everything else is excluded. Lives at the bottom of the frames
        # column because it is the last step of the workflow, not the first.
        def render_export_panel
          approved = @scene.frames.approved.count
          # Renderable means approved AND an active plate with an actual
          # image — an approved frame holding only the intertitle stub is
          # not enough, and saying otherwise is what made this panel
          # confusing.
          renderable = @scene.frames.approved.count do |f|
            f.active_plate&.ready? && f.active_plate.file_path.present?
          end
          div(class: "export-panel") do
            if renderable.zero?
              strong { "animatic export" }
              note = if approved.positive?
                " — #{approved} frame#{approved == 1 ? ' is' : 's are'} approved but #{approved == 1 ? 'it has' : 'they have'} no imagery yet. Generate or upload a plate and activate it first (steps 2–3 above)."
              else
                " — nothing to render yet. Export uses only approved frames that have imagery; work through steps 1–4 above first."
              end
              span(class: "export-note") { note }
            else
              strong { "animatic export" }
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
                button { @export_state&.dig("file") ? "re-render mp4" : "export mp4" }
              end
            end
          end
        end

        # Expandable workflow guide — the editor surface is dense and the
        # frame→plate→approval pipeline is not obvious on first contact.
        # Kept honest with the actual control names rendered below.
        def render_workflow_help
          details(class: "workflow-help") do
            summary { "how this editor works — the frame → plate → approval pipeline" }
            ol do
              li do
                strong { "1 · Shape the scene's imagery. " }
                span { "Edit motif / elsewhere / intertitle in the prompt & notes panel on the right — these feed the generation prompt for every plate in this scene. Changes save automatically when you click out of a field." }
              end
              li do
                strong { "2 · Get imagery onto a frame. " }
                span { "Each frame below has a generate plate button (uses the scene's prompt, costs a few cents) or upload plate for your own image. You can stack several plates on one frame and compare them." }
              end
              li do
                strong { "3 · Pick the winner. " }
                span { "Click activate on the plate you want the frame to use. Only the active plate is ever rendered or shown." }
              end
              li do
                strong { "4 · Time it, then approve it. " }
                span { "Drag the frame on the timeline (edges resize, snaps to section/line boundaries) or use the numeric in/out fields. When the frame looks right, hit approve — approval is what makes a frame renderable. Note: activating a different plate on an approved frame drops it back to draft, so approve after choosing imagery." }
              end
              li do
                strong { "5 · Split frames for visual variety. " }
                span { "One frame per song is a slideshow. Scrub the playhead and use split at playhead to cut a frame in two, then give each half its own imagery." }
              end
              li do
                strong { "6 · Export. " }
                span { "The export panel at the bottom renders approved frames to an mp4 animatic with the song's audio and intertitle cards." }
              end
            end
          end
        end

        def render_notes_panel


          form(class: "notes", action: "/trip/storyboard/scenes/#{@scene.id}", method: "post", data: { action: "focusin->triptych--storyboard-timeline#snapshot focusout->triptych--storyboard-timeline#autosubmit" }) do
            input(type: "hidden", name: "authenticity_token", value: @token)
            input(type: "hidden", name: "_method", value: "patch")
            h3 { "prompt & notes" }
            render_suggestions
            %w[intertitle motif elsewhere transition motion_note].each do |f|
              label do
                span { f.tr("_", " ") }
                textarea(name: f) { @scene.public_send(f).to_s }
              end
            end
            label do
              span { "lyric influence" }
              select(name: "lyric_influence") do
                option(value: "") { "board default (#{@board.effective_lyric_influence})" }
                Triptych::Storyboard::Board::LYRIC_INFLUENCES.each { |v| option(value: v, selected: @scene.lyric_influence == v) { v } }
              end
            end
            button { "Save scene text" }
          end
        end

        def render_frame(frame)
          article(class: "frame #{frame.status}") do
            h3 { "#{frame.name} · #{frame.status} · #{frame.in_ms.inspect}–#{frame.out_ms.inspect}ms" }
            div(class: "plates") do
              frame.plates.each do |plate|
                div(class: "plate #{'active' if frame.active_plate_id == plate.id}") do
                  if plate.thumb_url_or_stream then img(src: plate.thumb_url_or_stream) else span(class: "stubart") { plate.frmt } end
                  small { "#{plate.frmt} / #{plate.status}" }
                  unless frame.active_plate_id == plate.id
                    form(action: "/trip/storyboard/plates/#{plate.id}/activate", method: "post") do
                      input(type: "hidden", name: "authenticity_token", value: @token)
                      button { "activate" }
                    end
                  end
                end
              end
            end
div(class: "genrow") do
  form(action: "/trip/storyboard/frames/#\{frame.id}/generate", method: "post") do
    input(type: "hidden", name: "authenticity_token", value: @token)
    button { "generate plate" }
  end
end
            div(class: "frameforms") do
              form(action: "/trip/storyboard/frames/#{frame.id}/plates", method: "post", enctype: "multipart/form-data") do
                input(type: "hidden", name: "authenticity_token", value: @token)
                input(type: "file", name: "image", accept: "image/*", required: true)
                button { "upload plate" }
              end
              form(action: "/trip/storyboard/frames/#{frame.id}", method: "post", data: { frame_form: frame.id }) do
                input(type: "hidden", name: "authenticity_token", value: @token)
                input(type: "hidden", name: "_method", value: "patch")
                input(type: "hidden", name: "snap_json", value: "")
                input(type: "number", name: "in_ms", value: frame.in_ms, size: 8)
                input(type: "number", name: "out_ms", value: frame.out_ms, size: 8)
                input(type: "text", name: "caption", value: frame.caption, placeholder: "caption / intertitle")
                button(name: "commit", value: "save") { "save" }
                button(name: "commit", value: "approve") { "approve" }
                button(name: "commit", value: "retire") { "retire" }
                span(class: "snapbtns") do
                  button(name: "commit", value: "snap_in_section", title: "snap frame start to nearest section boundary") { "in⇢section" }
                  button(name: "commit", value: "snap_in_line", title: "snap frame start to nearest lyric line") { "in⇢line" }
                  button(name: "commit", value: "snap_out_section", title: "snap frame end to nearest section boundary") { "out⇢section" }
                  button(name: "commit", value: "snap_out_line", title: "snap frame end to nearest lyric line") { "out⇢line" }
                end
              end
              form(action: "/trip/storyboard/frames/#{frame.id}/split", method: "post") do
                input(type: "hidden", name: "authenticity_token", value: @token)
                input(type: "hidden", name: "at_ms", value: "", data: { "triptych--storyboard-timeline-target": "splitms" })
                button(type: "submit") { "split at playhead" }
              end
            end
          end
        end

        def css
          base = <<~CSS
            body{margin:0;background:var(--cyc-black,#140d09);color:var(--cyc-white,#f4e8d1);font-family:var(--font-mono,'Courier Prime',monospace);font-size:14px}
            a{color:var(--rose-light,#d9a05b)}
            header{padding:20px 24px 12px;border-bottom:1px solid var(--cobalt,#6e351a)}
            .headrow{display:flex;align-items:baseline;gap:20px}
            h1{font-family:var(--font-display,'Cinzel Decorative',serif);font-size:1.5rem;margin:0}
            nav{margin-top:10px}nav a{margin-right:16px;text-transform:uppercase;font-size:.75rem;letter-spacing:.1em}
            .on{color:var(--amber,#ff6b2b)}
            .notice{margin:12px 24px;color:var(--amber,#ff6b2b)}
            section{padding:20px 24px}
            .board-meta{display:flex;align-items:baseline;gap:20px;flex-wrap:wrap}
            .coverage{font-size:.75rem;opacity:.7}
            .grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(170px,1fr));gap:16px;margin-top:16px}
            .card{border:1px solid var(--cobalt,#6e351a);padding:10px;text-decoration:none;display:block;color:inherit}
            .card img{width:100%;aspect-ratio:9/16;object-fit:cover;background:var(--cyc-black-2,#1f140e)}
            .stubart{aspect-ratio:9/16;display:flex;align-items:center;padding:12px;color:var(--rose-light,#d9a05b);background:var(--cyc-black-2,#1f140e);font-style:italic;font-size:.8rem}
            .card strong,.card small{display:block;margin-top:8px}
            .card small{opacity:.65;font-size:.7rem}
            .card.approved{border-color:var(--amber,#ff6b2b)}
            .card.stub{opacity:.75}
            .scenerow{display:flex;align-items:baseline;gap:16px}
            .badge{font-size:.65rem;letter-spacing:.12em;padding:3px 8px;border:1px solid}
            .badge.measured{color:#9be29b;border-color:#9be29b}
            .badge.estimated{color:var(--amber,#ff6b2b);border-color:var(--amber,#ff6b2b)}
            .badge.none{color:#999;border-color:#555}
            .timeline{margin:14px 0}
            .tl-wave{position:relative;height:96px;background:var(--cyc-black-2,#1f140e);cursor:crosshair;overflow:hidden}
            .tl-wave img{width:100%;height:100%;display:block;opacity:.8}
            .tl-frame{position:absolute;top:0;height:100%;border-left:1px solid var(--amber,#ff6b2b);background:rgba(255,180,94,.08);pointer-events:none}
            .tl-frame.approved{background:rgba(155,226,155,.12);border-left-color:#9be29b}
            .tl-playhead{position:absolute;top:0;bottom:0;width:2px;background:var(--cyc-white,#f4e8d1);left:0;pointer-events:none}
            .tl-transport{display:flex;gap:14px;align-items:center;margin-top:6px}
            .splitform{display:inline}
            .editor{display:grid;grid-template-columns:1fr 340px 260px;gap:24px;margin-top:18px}
            .frame{border:1px solid var(--cobalt,#6e351a);margin-bottom:16px;padding:12px}
            .frame.approved{border-color:#9be29b}
            .plates{display:grid;grid-template-columns:repeat(auto-fill,110px);gap:10px;margin-bottom:10px}
            .plate{border:1px solid var(--cobalt-deep,#3d1e10);padding:6px;font-size:.7rem}
            .plate.active{border-color:var(--amber,#ff6b2b)}
            .plate img{width:100%;aspect-ratio:9/16;object-fit:cover}
            .frameforms form{margin:6px 0}
            textarea,input,select,button{background:var(--cyc-black-2,#1f140e);color:var(--cyc-white,#f4e8d1);border:1px solid var(--cobalt,#6e351a);padding:8px;margin:4px 2px;font-family:inherit}
            textarea{width:100%;min-height:74px}
            .notes h3{margin-top:0;font-size:.8rem;text-transform:uppercase;letter-spacing:.12em}
            .notes label{display:block;margin-bottom:8px;font-size:.75rem}
            .notes span{display:block;opacity:.7;text-transform:uppercase;font-size:.65rem;letter-spacing:.1em}
            button{cursor:pointer;color:var(--amber,#ffb45e)}
            .struct{margin-top:6px}
            .batch-panel{border:1px solid var(--cobalt,#6e351a);padding:10px 14px;margin-bottom:16px;font-size:.8rem}.batch-panel form{display:inline}.batch-panel .hint{opacity:.7}
            .genrow{margin-bottom:6px}
            .tl-row{position:relative;height:22px;margin-top:2px;font-size:.6rem}
            .tl-section{position:absolute;top:0;height:100%;border-left:1px solid var(--cobalt,#6e351a);padding-left:3px;opacity:.8;overflow:hidden;white-space:nowrap;color:var(--rose-light,#d9a05b)}
            .tl-section.est{border-left-style:dashed;opacity:.55}
            .tl-line{position:absolute;top:6px;height:8px;background:var(--rose-light,#d9a05b);opacity:.45}
            .tl-beat{position:absolute;top:2px;width:1px;height:16px;background:var(--amber,#ff6b2b);opacity:.35}
            .tl-frame{pointer-events:auto;cursor:grab}
            .tl-edge{position:absolute;top:0;bottom:0;width:7px;cursor:ew-resize}
            .tl-edge.l{left:0;border-left:2px solid rgba(255,180,94,.6)}
            .tl-edge.r{right:0;border-right:2px solid rgba(255,180,94,.6)}
            .tl-hint{font-size:.62rem;opacity:.55;margin-left:auto}
            .layerbtn{font-size:.65rem}
            .timing-warning{margin:12px 24px;padding:10px 14px;border:1px solid var(--amber,#ff6b2b);color:var(--amber,#ff6b2b)}
            .lyrics-rail h3{margin-top:0;font-size:.8rem;text-transform:uppercase;letter-spacing:.12em}
            .rail-note{font-size:.62rem;opacity:.6;font-style:italic}
            .lyric-line{display:flex;gap:8px;font-size:.7rem;padding:2px 4px;cursor:pointer;line-height:1.5}
            .lyric-line:hover{background:rgba(255,180,94,.08)}
            .lyric-line.active{background:rgba(255,180,94,.18);color:var(--amber,#ffb45e)}
            .lyric-line .lt{opacity:.5;min-width:34px}
            .snapbtns button{font-size:.62rem;padding:4px 6px}
            .suggestions{font-size:.65rem;opacity:.75;border:1px dashed var(--cobalt,#6e351a);padding:8px;margin-bottom:10px}
            .suggestions p{margin:4px 0}
            .suggestions strong{font-size:.6rem;text-transform:uppercase;letter-spacing:.1em}
            .triptych-cols{display:grid;grid-template-columns:repeat(3,1fr);gap:14px;margin-top:14px}
            .triptych-col{border:1px solid var(--cobalt,#6e351a);padding:10px}
            .triptych-col h3{margin:0 0 8px;font-size:.75rem;text-transform:uppercase;letter-spacing:.1em}
            .colframes{position:relative;height:120px;background:var(--cyc-black-2,#1f140e);overflow:hidden}
            .colframe{position:absolute;top:0;height:100%;overflow:hidden;border-left:1px solid var(--amber,#ff6b2b)}
            .colframe img{height:100%;width:100%;object-fit:cover}
            .colframe span{font-size:.55rem;font-style:italic;padding:4px;display:block}
            .colframe.approved{border-left-color:#9be29b}
            .colnotes{margin-top:8px}
            .colnotes textarea{min-height:40px;font-size:.7rem}
            .lint{margin-top:8px;font-size:.62rem;color:var(--amber,#ffb45e)}
            .lint p{margin:3px 0}
            .lintflag{font-size:.62rem;color:var(--amber,#ffb45e);margin-left:8px}
            .lintchip{color:var(--amber,#ffb45e)}
            .triptych-link{font-size:.68rem;margin-left:12px}
            .sequence{margin:14px 0}
            .sequence h3{font-size:.75rem;text-transform:uppercase;letter-spacing:.1em}
            .seqstrip{display:flex;height:44px;border:1px solid var(--cobalt,#6e351a)}
            .seqblock{display:flex;align-items:center;justify-content:center;overflow:hidden;border-right:1px solid var(--cyc-black,#140d09);font-size:.6rem;text-decoration:none;color:inherit;background:var(--cyc-black-2,#1f140e)}
            .seqblock.approved{background:rgba(155,226,155,.15)}
            .seqblock.draft{background:rgba(255,180,94,.08)}
            .seqblock.missing{opacity:.4}
            .workflow-help{border:1px dashed var(--cobalt,#6e351a);padding:10px 14px;margin-bottom:14px;font-size:.8rem}
            .workflow-help summary{cursor:pointer;color:var(--amber,#ff6b2b);text-transform:uppercase;font-size:.7rem;letter-spacing:.1em}
            .workflow-help ol{margin:10px 0 4px;padding-left:20px}
            .workflow-help li{margin-bottom:8px;line-height:1.45}
            .workflow-help strong{color:var(--amber,#ff6b2b)}
            .export-panel{border:1px solid var(--cobalt,#6e351a);padding:12px 14px;margin-top:16px;font-size:.85rem}
            .export-note{opacity:.75}
            .export-status{margin:6px 0}
            .batch-panel.export{margin-bottom:10px}
            @media(max-width:1100px){.editor{grid-template-columns:1fr}.triptych-cols{grid-template-columns:1fr}}



          CSS
          styleset ? "#{styleset.root_css}\n#{base}" : base
        end
      end
    end
  end
end
