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

        def initialize(board:, scene:, item:, timing:, waveform_url:, token:, notice: nil, batch: nil)
          @board, @scene, @item, @timing, @waveform_url, @batch = board, scene, item, timing, waveform_url, batch
          @token, @notice = token, notice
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
          section do
            div(class: "board-meta") do
              h2 { "seventeen dreams — alphabetical, not ordered" }
              span(class: "coverage") { coverage_text }
            end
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
          end
        end

        # ── Scene editor ─────────────────────────────────────────────────────

        def render_scene
          section(class: "scene", data: { controller: "storyboard-timeline", "storyboard-timeline-audio-url-value": @item&.stream_url.to_s, "storyboard-timeline-pending-value": scene_has_pending? }) do
            div(class: "scenerow") do
              a(href: "/trip/storyboard/#{@board.realm}") { "← board" }
              h2 { @scene.name }
              render_quality_badge
            end
            render_timeline
            div(class: "editor") do
              div(class: "frames-col") do
                @scene.frames.select { |f| f.status != "retired" }.each { |f| render_frame(f) }
                form(action: "/trip/storyboard/scenes/#{@scene.id}/draft_structure", method: "post") do
                  input(type: "hidden", name: "authenticity_token", value: @token)
                  button(class: "struct") { "Draft from structure (replaces draft frames)" }
                end
              end
              render_notes_panel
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
          div(class: "timeline", data: { "storyboard-timeline-target": "lane", duration_ms: duration }) do
            div(class: "tl-wave", data: { "storyboard-timeline-target": "scrubber", action: "click->storyboard-timeline#scrub" }) do
              img(src: @waveform_url, alt: "waveform", draggable: false) if @waveform_url
              @scene.frames.select { |f| f.status != "retired" && f.in_ms && f.out_ms }.each do |f|
                left = (f.in_ms.to_f / duration * 100).round(3)
                width = ((f.out_ms - f.in_ms).to_f / duration * 100).round(3)
                div(class: "tl-frame #{f.status}", style: "left:#{left}%;width:#{width}%", title: "#{f.name} #{f.in_ms}–#{f.out_ms}") { "" }
              end
              div(class: "tl-playhead", data: { "storyboard-timeline-target": "playhead" }) { "" }
            end
            div(class: "tl-transport") do
              button(type: "button", data: { action: "storyboard-timeline#toggle" }) { "play / pause" }
              span(data: { "storyboard-timeline-target": "clock" }) { "0:00" }
            end
          end
        end

        def render_notes_panel
          form(class: "notes", action: "/trip/storyboard/scenes/#{@scene.id}", method: "post", data: { action: "focusin->storyboard-timeline#snapshot focusout->storyboard-timeline#autosubmit" }) do
            input(type: "hidden", name: "authenticity_token", value: @token)
            input(type: "hidden", name: "_method", value: "patch")
            h3 { "prompt & notes" }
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
              form(action: "/trip/storyboard/frames/#{frame.id}", method: "post") do
                input(type: "hidden", name: "authenticity_token", value: @token)
                input(type: "hidden", name: "_method", value: "patch")
                input(type: "number", name: "in_ms", value: frame.in_ms, size: 8)
                input(type: "number", name: "out_ms", value: frame.out_ms, size: 8)
                input(type: "text", name: "caption", value: frame.caption, placeholder: "caption / intertitle")
                button(name: "commit", value: "save") { "save" }
                button(name: "commit", value: "approve") { "approve" }
                button(name: "commit", value: "retire") { "retire" }
              end
              form(action: "/trip/storyboard/frames/#{frame.id}/split", method: "post") do
                input(type: "hidden", name: "authenticity_token", value: @token)
                input(type: "hidden", name: "at_ms", value: "", data: { "storyboard-timeline-target": "splitms" })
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
            .editor{display:grid;grid-template-columns:1fr 360px;gap:24px;margin-top:18px}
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
            @media(max-width:900px){.editor{grid-template-columns:1fr}}
          CSS
          styleset ? "#{styleset.root_css}\n#{base}" : base
        end
      end
    end
  end
end
