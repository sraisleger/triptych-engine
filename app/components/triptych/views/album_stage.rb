module Triptych
  module Views
    class AlbumStage < Triptych::ApplicationComponent
      # Album playback surface (spec §5.6): Night Cyclorama tokens copied from
      # the incumbent Stage (no shared-file edits), track strip reusing tl-*
      # timeline shapes (tracks-in-album instead of sections-in-take), three
      # variant plates (display-only in Phase 2 — switching lands in Phase 3),
      # basic transport. Honest per-track badges come from the resolver-backed
      # track map embedded as JSON.
      def initialize(album:, session:, track_map:, stream_url:)
        @album = album
        @session = session
        @track_map = track_map
        @stream_url = stream_url
        @total_duration = track_map.sum { |t| t[:duration] }
        @active_variant = session.album_variant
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
        title { "Triptych — #{@album.title}" }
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
        div(class: "album-stage",
            "data-controller": "triptych--album-player",
            "data-triptych--album-player-playlist-url-value": @stream_url,
            "data-triptych--album-player-session-id-value": @session.id.to_s,
            "data-triptych--album-player-album-id-value": @album.id.to_s,
            "data-triptych--album-player-track-map-value": @track_map.to_json) do
          render_now_playing
          render_variant_plates
          render_transport
          render_track_strip
          render_track_list
        end
      end

      def render_now_playing
        div(class: "now-playing") do
          div(class: "np-label") { "Album — Variant #{active_variant_name}" }
          div(class: "np-title", "data-triptych--album-player-target": "nowTitle") do
            @track_map.first&.dig(:work_title) || @album.title
          end
          div(class: "np-meta") do
            span { "#{@track_map.size} tracks" }
            span(class: "dot") { "·" }
            span { format_duration(@total_duration) }
          end
          div(class: "np-variant", "data-triptych--album-player-target": "variantNote") do
            "variant #{active_variant_name} · keys 1 / 2 / 3 switch · ← / → tracks"
          end
        end
      end

      def render_variant_plates
        div(class: "variant-plates") do
          @album.variants_ordered.each do |variant|
            active = variant.id == @active_variant&.id
            button(class: "plate-btn #{'active' if active}",
                   "data-action": "click->triptych--album-player#switchVariant",
                   "data-variant-key": variant.key,
                   "data-triptych--album-player-target": "plate",
                   title: "Switch to variant #{variant.key} — #{variant.name}") do
              span(class: "plate-key") { variant.key }
              span(class: "plate-name") { variant.name }
            end
          end
        end
      end

      def render_transport
        div(class: "transport") do
          button(class: "btn-play", "data-action": "click->triptych--album-player#toggle") { "▶" }
          button(class: "btn-seek", "data-action": "click->triptych--album-player#seekBack") { "◀◀ 10s" }
          button(class: "btn-seek", "data-action": "click->triptych--album-player#seekFwd") { "10s ▶▶" }
          button(class: "btn-seek", "data-action": "click->triptych--album-player#prevTrack", title: "Previous track (←)") { "⏮" }
          button(class: "btn-seek", "data-action": "click->triptych--album-player#nextTrack", title: "Next track (→)") { "⏭" }

          div(class: "time-display") do
            span("data-triptych--album-player-target": "currentTime") { "0:00" }
            span(class: "time-sep") { "/" }
            span { format_duration(@total_duration) }
          end
        end
        div(class: "progress-bar") do
          div(class: "progress-fill", "data-triptych--album-player-target": "progress", style: "width: 0%")
        end
      end

      def render_track_strip
        div(class: "track-strip") do
          div(class: "panel-label") { "Tracks — click to seek · ←/→ step · 1/2/3 variants" }
          div(class: "timeline-track") do
            @track_map.each do |track|
              width = @total_duration.positive? ? (track[:duration] / @total_duration) * 100 : (100.0 / @track_map.size)
              div(class: "tl-segment",
                  style: "flex: 0 0 #{width}%",
                  "data-track-position": track[:position],
                  "data-start-time": track[:start],
                  "data-action": "click->triptych--album-player#seekTo") do
                span(class: "tl-kind") { " #{track[:position]} · #{track[:work_title].truncate(18)} " }
              end
            end
            div(class: "tl-progress", "data-triptych--album-player-target": "tlProgress", style: "width: 0%")
          end
        end
      end

      def render_track_list
        div(class: "track-list") do
          @track_map.each do |track|
            div(class: "track-row status-#{track[:status]}") do
              span(class: "track-position") { track[:position].to_s }
              span(class: "track-title") { track[:work_title] }
              span(class: "track-duration") { format_duration(track[:duration]) }
              span(class: "track-badge") { badge_for(track) }
            end
          end
        end
      end

      def badge_for(track)
        return "rendering…" if track[:take_id] && !track[:segment_ready]
        return "no ready take" if track[:status] == "missing"
        return "fallback · #{track[:reason].humanize}" if track[:status] == "fallback"
        "cohort match"
      end

      def active_variant_name
        @active_variant ? "#{@active_variant.key} — #{@active_variant.name}" : "—"
      end

      def format_duration(seconds)
        return "—" unless seconds && seconds.positive?
        m = (seconds / 60).to_i
        s = (seconds % 60).round
        "#{m}:#{s.to_s.rjust(2, '0')}"
      end

      def css
        <<~CSS
          :root {
            --cyc-black: #04040a;
            --cyc-black-2: #060714;
            --cobalt-deep: #101a3c;
            --cobalt: #2a3a6f;
            --cobalt-light: #3d5290;
            --rose-deep: #33204a;
            --rose: #5b2c46;
            --rose-light: #e08aa5;
            --amber: #ffb45e;
            --amber-dim: #8a6233;
            --cyc-white: #e8f4ff;
            --cyc-white-dim: rgba(232, 244, 255, 0.42);
            --cyc-night: linear-gradient(to top, #04040a 0%, #060714 100%);
            --font-display: 'Saira Stencil One', Impact, sans-serif;
            --font-mono: 'IBM Plex Mono', ui-monospace, 'SF Mono', monospace;
            --text-display: clamp(1.75rem, 5vw, 2.125rem);
            --text-cue: 0.75rem;
            --text-data: 0.6875rem;
            --text-micro: 0.625rem;
            --cyc-space-xs: 4px;
            --cyc-space-sm: 8px;
            --cyc-space-md: 16px;
            --cyc-space-lg: 24px;
            --cyc-space-xl: 40px;
            --cyc-ease: cubic-bezier(0.4, 0, 0.2, 1);
            --cyc-duration: 600ms;
            --cyc-duration-fast: 200ms;
          }
          * { margin: 0; padding: 0; box-sizing: border-box; }
          body { font-family: var(--font-mono); background: var(--cyc-night); color: var(--cyc-white); font-size: var(--text-data); line-height: 1.5; min-height: 100vh; }
          .album-stage { min-height: 100vh; display: flex; flex-direction: column; padding: var(--cyc-space-xl); max-width: 980px; margin: 0 auto; }

          .now-playing { text-align: center; margin-bottom: var(--cyc-space-xl); }
          .np-label { font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; color: var(--cyc-white-dim); margin-bottom: var(--cyc-space-sm); }
          .np-title { font-family: var(--font-display); font-size: var(--text-display); letter-spacing: 0.24em; text-transform: uppercase; line-height: 1.1; margin-bottom: var(--cyc-space-sm); }
          .np-meta { font-size: var(--text-data); font-variant-numeric: tabular-nums; color: var(--cyc-white-dim); display: flex; gap: var(--cyc-space-sm); justify-content: center; align-items: center; }
          .dot { color: var(--cyc-white-dim); }

          .variant-plates { display: flex; gap: var(--cyc-space-lg); justify-content: center; margin-bottom: var(--cyc-space-xl); }
          .plate-btn {
            background: transparent; border: none; border-radius: 0;
            color: var(--cyc-white-dim); font-family: var(--font-mono); cursor: pointer;
            display: flex; flex-direction: column; align-items: center; gap: var(--cyc-space-xs);
            padding: var(--cyc-space-sm) var(--cyc-space-md);
            transition: color var(--cyc-duration-fast) var(--cyc-ease);
          }
          .plate-btn.active { color: var(--amber); }
          .plate-btn.loading { opacity: 0.45; animation: plate-pulse 1.2s ease-in-out infinite; }
          .plate-btn.error { color: var(--rose-light); }
          @keyframes plate-pulse { 0%, 100% { opacity: 0.45; } 50% { opacity: 0.9; } }
          .plate-key { font-family: var(--font-display); font-size: var(--text-display); letter-spacing: 0.14em; }
          .plate-name { font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; }

          .transport { display: flex; align-items: center; gap: var(--cyc-space-md); margin-bottom: var(--cyc-space-lg); }
          .btn-play, .btn-seek {
            background: transparent; border: none; border-radius: 0;
            color: var(--cyc-white); font-family: var(--font-mono); font-size: var(--text-cue);
            cursor: pointer; padding: var(--cyc-space-xs) var(--cyc-space-sm);
            transition: color var(--cyc-duration-fast) var(--cyc-ease);
            letter-spacing: 0.1em; text-transform: uppercase;
          }
          .btn-play:hover, .btn-seek:hover { color: var(--amber); }
          .btn-play.playing { color: var(--amber); }
          .time-display { font-size: var(--text-data); font-variant-numeric: tabular-nums; color: var(--cyc-white-dim); margin-left: auto; }
          .time-sep { color: var(--cyc-white-dim); margin: 0 var(--cyc-space-xs); }

          .progress-bar { width: 100%; height: 1px; background: var(--cyc-white-dim); margin-bottom: var(--cyc-space-lg); }
          .progress-fill { height: 100%; background: var(--cyc-white); transition: width 0.2s linear; }

          .track-strip { margin-bottom: var(--cyc-space-lg); }
          .panel-label { font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; color: var(--cyc-white-dim); margin-bottom: var(--cyc-space-sm); }
          .timeline-track { position: relative; display: flex; height: 1px; background: var(--cyc-white-dim); margin-bottom: var(--cyc-space-md); }
          .tl-segment { cursor: pointer; transition: opacity var(--cyc-duration-fast) var(--cyc-ease), height var(--cyc-duration-fast) var(--cyc-ease); position: relative; height: 1px; }
          .tl-segment:hover { opacity: 0.7; }
          .tl-segment.active { height: 3px; margin-top: -1px; }
          .tl-segment.active .tl-kind { color: var(--cyc-white); font-weight: 600; }
          .tl-kind { font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.1em; position: absolute; bottom: -16px; left: 50%; transform: translateX(-50%); white-space: nowrap; color: var(--cyc-white-dim); }
          .tl-progress { position: absolute; top: -1px; left: 0; height: 3px; background: var(--cyc-white); z-index: 1; transition: width 0.2s linear; pointer-events: none; }

          .track-list { margin-top: var(--cyc-space-lg); display: flex; flex-direction: column; gap: 2px; }
          .track-row { display: flex; align-items: center; gap: var(--cyc-space-md); padding: var(--cyc-space-xs) 0; border: none; border-left: 1px solid var(--cyc-white-dim); padding-left: var(--cyc-space-md); }
          .track-row.status-missing { border-left-color: var(--amber-dim); }
          .track-position { font-size: var(--text-micro); font-variant-numeric: tabular-nums; color: var(--cyc-white-dim); }
          .track-title { font-size: var(--text-data); font-weight: 500; color: var(--cyc-white); flex: 1; }
          .track-duration { font-size: var(--text-data); font-variant-numeric: tabular-nums; color: var(--cyc-white-dim); }
          .track-badge { font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.1em; color: var(--cobalt-light); }
          .track-row.status-fallback .track-badge { color: var(--rose-light); }
          .track-row.status-missing .track-badge { color: var(--amber); }
          .np-variant { font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; color: var(--cyc-white-dim); margin-top: var(--cyc-space-sm); }
          .np-variant.pending { color: var(--amber); }
        CSS
      end
    end
  end
end
