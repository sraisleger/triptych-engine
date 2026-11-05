module Triptych
  module Views
    class StyleStudio < Triptych::ApplicationComponent
      def initialize(session:, take:, style_options:, songs:)
        @session = session
        @take = take
        @style_options = style_options
        @songs = songs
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
        title { "Triptych Style Studio" }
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
        div(class: "style-studio",
            "data-controller": "triptych--transport triptych--style-studio",
            "data-triptych--transport-playlist-url-value": "/trip/sessions/#{@session.id}/stream/playlist.m3u8",
            "data-triptych--transport-session-id-value": @session.id.to_s,
            "data-triptych--style-studio-session-id-value": @session.id.to_s) do
          render_header
          render_style_selector
          render_song_selector
          render_transport
          render_section_timeline
          render_now_playing
        end
      end

      def render_header
        div(class: "studio-header") do
          div(class: "studio-title") { "STYLE STUDIO" }
          div(class: "studio-subtitle") { "Genre switching for the same song" }
        end
      end

      def render_style_selector
        div(class: "style-selector", id: "style-selector") do
          div(class: "selector-label") { "STYLE" }
          div(class: "style-buttons") do
            @style_options.each do |opt|
              cohort = opt[:cohort]
              is_current = opt[:is_current]
              button(
                class: "style-btn#{is_current ? ' active' : ''}",
                "data-action": "click->triptych--style-studio#switchStyle",
                "data-style-slug": cohort&.slug,
                "data-take-id": opt[:takes].first.id
              ) do
                span(class: "style-btn-label") { cohort&.name || cohort&.slug || "—" }
                span(class: "style-btn-count") { opt[:takes].size.to_s }
              end
            end
            if @style_options.empty?
              span(class: "style-empty") { "No style variants available" }
            end
          end
        end
      end

      def render_song_selector
        div(class: "song-selector") do
          div(class: "selector-label") { "SONG" }
          select(
            class: "song-dropdown",
            "data-action": "change->triptych--style-studio#switchSong",
            "data-triptych--style-studio-target": "songSelect"
          ) do
            option(value: "", selected: true) { "— Current: #{@take.work&.title} —" }
            @songs.each do |song|
              is_current = song[:id] == @take.work_id
              option(value: song[:archetype_key], selected: is_current) { song[:title] }
            end
          end
        end
      end

      def render_transport
        div(class: "transport") do
          button(class: "btn-play", "data-action": "click->triptych--transport#toggle") { "▶" }
          button(class: "btn-seek", "data-action": "click->triptych--transport#seekBack") { "◀◀ 10s" }
          button(class: "btn-seek", "data-action": "click->triptych--transport#seekFwd") { "10s ▶▶" }

          div(class: "time-display") do
            span("data-triptych--transport-target": "currentTime") { "0:00" }
            span(class: "time-sep") { "/" }
            span("data-triptych--style-studio-target": "duration") { format_duration(@take.duration_seconds) }
          end

          div(class: "progress-bar") do
            div(class: "progress-fill", "data-triptych--transport-target": "progress", style: "width: 0%")
          end
        end
      end

      def render_section_timeline
        sections = @take.sections.ordered.to_a
        return if sections.empty?

        div(class: "section-timeline") do
          div(class: "timeline-track") do
            sections.each do |section|
              pct = (@take.duration_seconds || 1).to_f
              width = ((section.end_time || 0) - (section.start_time || 0)) / pct * 100
              div(class: "tl-segment",
                  style: "width: #{width}%",
                  "data-start-time": section.start_time,
                  "data-action": "click->triptych--transport#seekTo") do
                span(class: "tl-kind") { section.kind }
              end
            end
          end
        end
      end

      def render_now_playing
        div(class: "now-playing") do
          div(class: "np-label") { "NOW PLAYING" }
          div(class: "np-title", "data-triptych--style-studio-target": "songTitle") { @take.work&.title || "Unknown" }
          div(class: "np-meta") do
            span("data-triptych--style-studio-target": "styleLabel") { @take.style_cohort&.name || @take.style_cohort&.slug || "—" }
            span(class: "dot") { "·" }
            span { @take.kind.upcase }
            span(class: "dot") { "·" }
            span { "#{@take.bpm&.round || '?'} BPM" }
          end
        end
      end

      def format_duration(seconds)
        return "—" unless seconds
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
          body { font-family: var(--font-mono); background: var(--cyc-black); color: var(--cyc-white); font-size: var(--text-data); line-height: 1.5; min-height: 100vh; }
          .style-studio { min-height: 100vh; display: flex; flex-direction: column; padding: var(--cyc-space-xl); max-width: 1200px; margin: 0 auto; }

          /* Header */
          .studio-header { text-align: center; margin-bottom: var(--cyc-space-xl); }
          .studio-title { font-family: var(--font-display); font-size: var(--text-display); letter-spacing: 0.24em; text-transform: uppercase; line-height: 1.1; }
          .studio-subtitle { font-family: var(--font-mono); font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; color: var(--cyc-white-dim); margin-top: var(--cyc-space-sm); }

          /* Selectors */
          .style-selector, .song-selector { margin-bottom: var(--cyc-space-lg); }
          .selector-label { font-family: var(--font-mono); font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; color: var(--cyc-white-dim); margin-bottom: var(--cyc-space-sm); }
          .style-buttons { display: flex; flex-wrap: wrap; gap: var(--cyc-space-sm); }
          .style-btn {
            background: transparent; border: 1px solid var(--cobalt-deep); border-radius: 0;
            color: var(--cyc-white-dim); font-family: var(--font-mono); font-size: var(--text-cue);
            cursor: pointer; padding: var(--cyc-space-sm) var(--cyc-space-md);
            transition: all var(--cyc-duration-fast) var(--cyc-ease);
            display: flex; align-items: center; gap: var(--cyc-space-xs);
            letter-spacing: 0.1em; text-transform: uppercase;
          }
          .style-btn:hover { border-color: var(--cobalt-light); color: var(--cyc-white); }
          .style-btn.active { border-color: var(--amber); color: var(--amber); background: rgba(255, 180, 94, 0.05); }
          .style-btn.loading { opacity: 0.4; pointer-events: none; }
          .style-btn-label { font-weight: 500; }
          .style-btn-count { font-size: var(--text-micro); color: var(--cyc-white-dim); }
          .style-empty { font-family: var(--font-mono); font-size: var(--text-data); color: var(--cyc-white-dim); }

          .song-dropdown {
            background: var(--cyc-black-2); border: 1px solid var(--cobalt-deep); border-radius: 0;
            color: var(--cyc-white); font-family: var(--font-mono); font-size: var(--text-cue);
            padding: var(--cyc-space-sm) var(--cyc-space-md); cursor: pointer; width: 100%; max-width: 400px;
          }
          .song-dropdown:focus { outline: none; border-color: var(--cobalt-light); }
          .song-dropdown option { background: var(--cyc-black-2); color: var(--cyc-white); }

          /* Transport */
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
          .time-display { font-family: var(--font-mono); font-size: var(--text-data); font-variant-numeric: tabular-nums; color: var(--cyc-white-dim); margin-left: auto; }
          .time-sep { color: var(--cyc-white-dim); margin: 0 var(--cyc-space-xs); }

          /* Progress */
          .progress-bar { width: 100%; height: 1px; background: var(--cyc-white-dim); margin-bottom: var(--cyc-space-lg); }
          .progress-fill { height: 100%; background: var(--cyc-white); transition: width 0.2s linear; }

          /* Section timeline */
          .section-timeline { margin-bottom: var(--cyc-space-lg); }
          .timeline-track { position: relative; display: flex; height: 1px; background: var(--cyc-white-dim); }
          .tl-segment { cursor: pointer; transition: opacity var(--cyc-duration-fast) var(--cyc-ease); position: relative; }
          .tl-segment:hover { opacity: 0.7; }
          .tl-kind { font-family: var(--font-mono); font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.1em; position: absolute; bottom: -16px; left: 50%; transform: translateX(-50%); white-space: nowrap; color: var(--cyc-white-dim); }

          /* Now playing */
          .now-playing { text-align: center; margin-top: var(--cyc-space-xl); }
          .np-label { font-family: var(--font-mono); font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; color: var(--cyc-white-dim); margin-bottom: var(--cyc-space-sm); }
          .np-title { font-family: var(--font-display); font-size: var(--text-display); letter-spacing: 0.24em; text-transform: uppercase; line-height: 1.1; margin-bottom: var(--cyc-space-sm); transition: opacity var(--cyc-duration-fast) var(--cyc-ease); }
          .np-title.switching { opacity: 0.3; }
          .np-meta { font-family: var(--font-mono); font-size: var(--text-data); font-variant-numeric: tabular-nums; color: var(--cyc-white-dim); display: flex; gap: var(--cyc-space-sm); justify-content: center; align-items: center; }
          .dot { color: var(--cyc-white-dim); }
        CSS
      end
    end
  end
end
