module Triptych
  module Views
    class Stage < Triptych::ApplicationComponent
      def initialize(session:, take:, seams: [], candidates: nil)
        @session = session
        @take = take
        @seams = seams
        @candidates = candidates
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
        title { "Triptych Stage" }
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
        phase = begin
          Triptych::Phases::SessionPhase.new(session: @session).current_phase
        rescue StandardError
          :opening
        end
        render_nav
        div(class: "stage phase-#{phase}", "data-controller": "triptych--transport triptych--beacon triptych--stage",
            "data-triptych--transport-playlist-url-value": "/trip/sessions/#{@session.id}/stream/playlist.m3u8",
            "data-triptych--transport-session-id-value": @session.id.to_s,
            "data-triptych--beacon-session-id-value": @session.id.to_s) do
          render_triptych_panels
          render_transport
          render SectionTimeline.new(session: @session, take: @take)
          render ModeSwitch.new(session: @session)
          render_mixer_if_stems
          render CutRibbon.new(session: @session)
          render_seams_panel
          render_reset_button
        end
      end

      def render_nav
        nav(class: "stage-topnav") do
          span(class: "stage-topnav-brand") { "TRIPTYCH" }
          div(class: "stage-topnav-links") do
            a(href: "/trip/catalog") { "Catalog" }
            a(href: "/trip/albums") { "Albums" }
            a(href: "/trip/readings") { "Readings" }
            a(href: "/trip/ops/takes") { "Takes" }
            a(href: "/trip/lab") { "Lab" }
          end
        end
      end

      def render_reset_button
        div(class: "reset-bar") do
          form(action: "/trip/sessions/#{@session.id}/reset", method: "post",
               "data-turbo-confirm": "Reset today's draw? This deletes all sessions and spreads.") do
            button(type: "submit", class: "btn-reset") { "Reset Draw" }
          end
        end
      end

      def render_triptych_panels
        div(class: "triptych-panels") do
          render Triptych::Panel::Past.new(session: @session)
          render Triptych::Panel::Now.new(session: @session, take: @take)
          render_deal_panel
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
            span { format_duration(@take.duration_seconds) }
          end

          div(class: "progress-bar") do
            div(class: "progress-fill", "data-triptych--transport-target": "progress", style: "width: 0%")
          end
        end
      end

      def render_mixer_if_stems
        return unless @take.stems.any?
        render Triptych::Views::MixerDrawer.new(take: @take, session: @session)
      end

      def render_deal_panel
        candidates = @candidates || Triptych::Recommend::Dealer.deal(@session)
        render Triptych::Panel::Deal.new(candidates: candidates, session: @session)
      end

      def render_seams_panel
        div(class: "seams-panel") do
          div(class: "sp-header") do
            span(class: "sp-title") { "All Candidate Seams" }
            span(class: "sp-count") { @seams.size.to_s }
          end

          if @seams.empty?
            div(class: "sp-empty") { "No seams available for this take" }
          else
            @seams.each do |seam|
              div(class: "seam-card grade-#{seam.grade}",
                  "data-controller": "triptych--slot",
                  "data-triptych--slot-seam-id-value": seam.id.to_s,
                  "data-triptych--slot-session-id-value": @session.id.to_s) do
                div(class: "sc-main") do
                  div(class: "sc-relation") { seam.relation }
                  div(class: "sc-target") do
                    span { seam.to_section.take.work&.title&.truncate(25) || "Unknown" }
                    span(class: "sc-kind") { seam.to_section.kind }
                  end
                  div(class: "sc-meta") do
                    span { seam.effective_score&.round(3).to_s }
                    span(class: "dot") { "·" }
                    span { seam.grade }
                    span(class: "dot") { "·" }
                    span { seam.bridge_strategy }
                    span(class: "dot") { "·" }
                    span { "#{seam.offset_ms}ms" }
                  end
                end
                div(class: "sc-actions") do
                  button(
                    class: "sc-audition",
                    "data-action": "click->triptych--slot#audition",
                    "data-triptych--slot-target": "auditionBtn",
                    title: "Preview 4s bridge"
                  ) { "▷" }
                  button(
                    class: "sc-commit",
                    "data-action": "click->triptych--slot#commit",
                    "data-triptych--slot-target": "commitBtn",
                    "data-seam-id": seam.id.to_s,
                    "data-quantize": seam.quantize
                  ) { "⇄" }
                end
              end
            end
          end
        end
      end

      def format_duration(seconds)
        return "—" unless seconds
        m = (seconds / 60).to_i
        s = (seconds % 60).round
        "#{m}:#{s.to_s.rjust(2, '0')}"
      end

      def format_time(seconds)
        return "0:00" unless seconds
        m = (seconds / 60).to_i
        s = (seconds % 60).round(2)
        "#{m}:#{s.to_s.rjust(5, '0')}"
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
            --cyc-night:    linear-gradient(to top, #04040a 0%, #060714 100%);
            --cyc-first:    linear-gradient(to top, #060714 0%, #101a3c 100%);
            --cyc-dawn:     linear-gradient(to top, #101a3c 0%, #33204a 50%, #5b2c46 100%);
            --cyc-day:      linear-gradient(to top, #5b2c46 0%, #e08aa5 50%, #e8e4d8 100%);
            --cyc-blackout: linear-gradient(to top, #04040a 0%, #04040a 100%);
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
          .stage-topnav {
            position: fixed;
            top: 0; left: 0; right: 0;
            display: flex;
            justify-content: space-between;
            align-items: center;
            padding: 0.75rem 1.5rem;
            background: rgba(4, 4, 10, 0.85);
            z-index: 10;
          }
          .stage-topnav-brand {
            font-family: var(--font-display);
            font-size: 0.625rem;
            letter-spacing: 0.24em;
            color: var(--cyc-white-dim);
          }
          .stage-topnav-links { display: flex; gap: 1.25rem; }
          .stage-topnav-links a {
            color: var(--cobalt-light);
            text-decoration: none;
            font-size: 0.625rem;
            text-transform: uppercase;
            letter-spacing: 0.14em;
          }
          .stage-topnav-links a:hover { color: var(--amber); }
          body { font-family: var(--font-mono); background: var(--cyc-night); color: var(--cyc-white); font-size: var(--text-data); line-height: 1.5; min-height: 100vh; }
          .stage { min-height: 100vh; display: flex; flex-direction: column; padding: var(--cyc-space-xl); transition: background var(--cyc-duration) var(--cyc-ease); }
          .stage.phase-opening    { background: var(--cyc-night); }
          .stage.phase-rising     { background: var(--cyc-first); }
          .stage.phase-midpoint   { background: var(--cyc-dawn); }
          .stage.phase-climax     { background: var(--cyc-day); color: #1a1a2e; }
          .stage.phase-resolution { background: var(--cyc-blackout); }

          /* ── Now Playing — lettered onto the cyc, centered above horizon ── */
          .now-playing { text-align: center; margin-bottom: var(--cyc-space-xl); }
          .np-label { font-family: var(--font-mono); font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; color: var(--cyc-white-dim); margin-bottom: var(--cyc-space-sm); }
          .np-title { font-family: var(--font-display); font-size: var(--text-display); letter-spacing: 0.24em; text-transform: uppercase; line-height: 1.1; margin-bottom: var(--cyc-space-sm); }
          .np-meta { font-family: var(--font-mono); font-size: var(--text-data); font-variant-numeric: tabular-nums; color: var(--cyc-white-dim); display: flex; gap: var(--cyc-space-sm); justify-content: center; align-items: center; }
          .dot { color: var(--cyc-white-dim); }

          /* ── Transport — minimal, keyboard-first, no buttons-as-rectangles ── */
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

          /* ── Progress — a thin line, cyc white fill ── */
          .progress-bar { width: 100%; height: 1px; background: var(--cyc-white-dim); margin-bottom: var(--cyc-space-lg); }
          .progress-fill { height: 100%; background: var(--cyc-white); transition: width 0.2s linear; }

          /* ── Section timeline — cue rail, horizontal line with named cues ── */
          .section-timeline { margin-bottom: var(--cyc-space-lg); }
          .timeline-track { position: relative; display: flex; height: 1px; background: var(--cyc-white-dim); }
          .tl-segment { cursor: pointer; transition: opacity var(--cyc-duration-fast) var(--cyc-ease), height var(--cyc-duration-fast) var(--cyc-ease); position: relative; }
          .tl-segment:hover { opacity: 0.7; }
          .tl-segment.active { opacity: 1; height: 3px; margin-top: -1px; }
          .tl-segment.active .tl-kind { color: var(--cyc-white); font-weight: 600; }
          .tl-kind { font-family: var(--font-mono); font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.1em; position: absolute; bottom: -16px; left: 50%; transform: translateX(-50%); white-space: nowrap; color: var(--cyc-white-dim); }
          .tl-seam-marker { position: absolute; top: -4px; bottom: -4px; width: 1px; background: var(--cobalt-light); z-index: 2; pointer-events: none; }
          .tl-armed { position: absolute; top: -6px; bottom: -6px; width: 2px; background: var(--amber); z-index: 3; pointer-events: none; animation: armed-pulse 1.5s ease-in-out infinite; }
          @keyframes armed-pulse { 0%, 100% { opacity: 0.4; } 50% { opacity: 1; } }
          .tl-progress { position: absolute; top: -1px; left: 0; height: 3px; background: var(--cyc-white); z-index: 1; transition: width 0.2s linear; pointer-events: none; }

          /* ── Mode switch — text with glow, not rectangles ── */
          .mode-switch { display: flex; gap: var(--cyc-space-md); margin-bottom: var(--cyc-space-lg); }
          .mode-btn {
            background: transparent; border: none; border-radius: 0;
            color: var(--cyc-white-dim); font-family: var(--font-mono); font-size: var(--text-micro);
            text-transform: uppercase; letter-spacing: 0.14em; cursor: pointer;
            transition: color var(--cyc-duration-fast) var(--cyc-ease);
            padding: var(--cyc-space-xs) 0;
          }
          .mode-btn:hover { color: var(--cyc-white); }
          .mode-btn.active { color: var(--amber); }

          /* ── Triptych panels — unboxed, lettered onto the cyc ── */
          .triptych-panels { display: flex; flex-direction: column; gap: var(--cyc-space-lg); margin-bottom: var(--cyc-space-lg); }
          .panel-now { transition: opacity var(--cyc-duration-fast) var(--cyc-ease); }
          .panel-now.updating { opacity: 0.3; }
          .panel-label { font-family: var(--font-mono); font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; color: var(--cyc-white-dim); margin-bottom: var(--cyc-space-sm); }
          .past-empty { font-family: var(--font-mono); font-size: var(--text-data); color: var(--cyc-white-dim); }
          .past-chip { display: flex; align-items: center; gap: var(--cyc-space-xs); padding: var(--cyc-space-xs) 0; font-family: var(--font-mono); font-size: var(--text-data); color: var(--cyc-white-dim); }
          .chip-icon { color: var(--cyc-white-dim); }
          .chip-label { color: var(--cyc-white-dim); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
          .past-chip.kind-seam .chip-icon { color: var(--cobalt-light); }
          .past-chip.kind-feedback .chip-icon { color: var(--amber-dim); }

          /* ── Now panel ── */
          .now-title { font-family: var(--font-display); font-size: var(--text-display); letter-spacing: 0.24em; text-transform: uppercase; line-height: 1.1; margin-bottom: var(--cyc-space-xs); }
          .now-meta { font-family: var(--font-mono); font-size: var(--text-data); font-variant-numeric: tabular-nums; color: var(--cyc-white-dim); display: flex; gap: var(--cyc-space-xs); align-items: center; }
          .now-kind { color: var(--cobalt-light); text-transform: uppercase; }
          .now-dot { color: var(--cyc-white-dim); }
          .now-section { font-family: var(--font-mono); font-size: var(--text-cue); color: var(--cyc-white-dim); margin-top: var(--cyc-space-sm); display: flex; gap: var(--cyc-space-xs); align-items: center; }
          .now-section-kind { text-transform: uppercase; letter-spacing: 0.1em; }
          .now-phase { font-family: var(--font-mono); font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; font-weight: 600; margin-top: var(--cyc-space-sm); display: inline-block; color: var(--phase-color, var(--cyc-white-dim)); }
          .now-phase::before { content: var(--phase-name, "") " "; }
          .phase-opening { --phase-color: var(--cobalt-light); --phase-name: "NIGHT"; }
          .phase-rising_action { --phase-color: var(--cobalt-light); --phase-name: "FIRST LIGHT"; }
          .phase-midpoint { --phase-color: var(--rose-light); --phase-name: "ROSE DAWN"; }
          .phase-climax { --phase-color: var(--cyc-white); --phase-name: "WHITE DAY"; }
          .phase-resolution { --phase-color: var(--cyc-white-dim); --phase-name: "BLACKOUT"; }

          /* ── Deal — houselights, four circles in a horizontal row ── */
          .deal-panel { margin-top: 0; }
          .deal-header { display: flex; align-items: baseline; gap: var(--cyc-space-sm); margin-bottom: var(--cyc-space-md); }
          .deal-title { font-family: var(--font-mono); font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; color: var(--cyc-white-dim); }
          .deal-sub { font-family: var(--font-mono); font-size: var(--text-micro); color: var(--cyc-white-dim); }
          .deal-slots { display: flex; gap: var(--cyc-space-lg); justify-content: center; }
          .deal-slot {
            background: transparent; border: none; border-radius: 50%;
            padding: var(--cyc-space-md); width: 80px; height: 80px;
            display: flex; flex-direction: column; align-items: center; justify-content: center;
            transition: background var(--cyc-duration-fast) var(--cyc-ease);
            position: relative; cursor: pointer;
          }
          .deal-slot::before {
            content: ''; position: absolute; inset: 0; border-radius: 50%;
            background: radial-gradient(circle at center, rgba(16, 26, 60, 0.4), transparent 70%);
            transition: background var(--cyc-duration-fast) var(--cyc-ease);
          }
          .deal-slot:hover::before { background: radial-gradient(circle at center, rgba(42, 58, 111, 0.6), transparent 70%); }
          .deal-slot.empty { opacity: 0.3; }
          .deal-slot.empty::before { background: radial-gradient(circle at center, rgba(16, 26, 60, 0.2), transparent 70%); }
          .deal-slot.role-deepen::before { background: radial-gradient(circle at center, rgba(42, 58, 111, 0.5), transparent 70%); }
          .deal-slot.role-shift::before { background: radial-gradient(circle at center, rgba(91, 44, 70, 0.5), transparent 70%); }
          .deal-slot.role-change::before { background: radial-gradient(circle at center, rgba(224, 138, 165, 0.4), transparent 70%); }
          .deal-slot.role-wild::before { background: radial-gradient(circle at center, rgba(255, 180, 94, 0.3), transparent 70%); }
          .deal-slot.keyboard-selected::before { background: radial-gradient(circle at center, rgba(255, 180, 94, 0.5), rgba(16, 26, 60, 0.3) 70%); }
          .slot-role-header { display: flex; align-items: center; gap: var(--cyc-space-xs); margin-bottom: var(--cyc-space-xs); position: relative; z-index: 1; }
          .slot-number { font-family: var(--font-mono); font-size: var(--text-micro); color: var(--cyc-white-dim); font-weight: 600; }
          .slot-role { font-family: var(--font-mono); font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; font-weight: 600; color: var(--cyc-white-dim); }
          .slot-empty { text-align: center; position: relative; z-index: 1; }
          .slot-empty-icon { font-family: var(--font-mono); font-size: var(--text-cue); color: var(--cyc-white-dim); display: block; }
          .slot-empty-text { font-family: var(--font-mono); font-size: var(--text-micro); color: var(--cyc-white-dim); margin-top: var(--cyc-space-xs); display: block; }
          .slot-content { margin-bottom: var(--cyc-space-xs); position: relative; z-index: 1; text-align: center; }
          .slot-work { font-family: var(--font-mono); font-size: var(--text-data); font-weight: 500; margin-bottom: 2px; color: var(--cyc-white); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; max-width: 72px; }
          .slot-meta { font-family: var(--font-mono); font-size: var(--text-micro); font-variant-numeric: tabular-nums; color: var(--cyc-white-dim); display: flex; gap: 2px; align-items: center; justify-content: center; }
          .slot-dot { color: var(--cyc-white-dim); }
          .slot-kind { color: var(--cobalt-light); text-transform: uppercase; }
          .slot-score-row { display: flex; align-items: center; gap: var(--cyc-space-xs); margin-top: var(--cyc-space-xs); position: relative; z-index: 1; justify-content: center; }
          .seam-badge { display: flex; align-items: center; gap: 2px; }
          .grade-dot { width: 6px; height: 6px; border-radius: 50%; }
          .grade-excellent .grade-dot { background: var(--cyc-white); }
          .grade-good .grade-dot { background: var(--cobalt-light); }
          .grade-usable .grade-dot { background: var(--rose-light); }
          .grade-risky .grade-dot { background: var(--amber-dim); }
          .grade-score { font-family: var(--font-mono); font-size: var(--text-micro); font-variant-numeric: tabular-nums; color: var(--cyc-white-dim); }
          .slot-heard { font-family: var(--font-mono); font-size: var(--text-micro); color: var(--cyc-white-dim); text-transform: uppercase; position: relative; z-index: 1; }
          .slot-audition, .slot-commit {
            background: transparent; border: none; border-radius: 0;
            color: var(--cyc-white-dim); font-family: var(--font-mono); font-size: var(--text-cue);
            cursor: pointer; width: auto; height: auto; padding: var(--cyc-space-xs);
            transition: color var(--cyc-duration-fast) var(--cyc-ease);
          }
          .slot-audition:hover, .slot-commit:hover { color: var(--amber); }
          .slot-audition.active { color: var(--amber); }
          .slot-actions { display: flex; gap: var(--cyc-space-xs); margin-top: var(--cyc-space-xs); position: relative; z-index: 1; justify-content: center; }

          /* ── Seams panel — lettered onto the cyc, no cards ── */
          .seams-panel { margin-top: var(--cyc-space-xl); }
          .sp-header { display: flex; align-items: center; gap: var(--cyc-space-sm); margin-bottom: var(--cyc-space-md); }
          .sp-title { font-family: var(--font-mono); font-size: var(--text-cue); text-transform: uppercase; letter-spacing: 0.14em; color: var(--cyc-white-dim); }
          .sp-count { font-family: var(--font-mono); font-size: var(--text-data); font-variant-numeric: tabular-nums; color: var(--cyc-white-dim); }
          .sp-empty { font-family: var(--font-mono); font-size: var(--text-data); color: var(--cyc-white-dim); padding: var(--cyc-space-md) 0; text-align: center; }
          .seam-card { display: flex; align-items: center; gap: var(--cyc-space-md); padding: var(--cyc-space-sm) 0; margin-bottom: 2px; border: none; border-left: 1px solid var(--cyc-white-dim); padding-left: var(--cyc-space-md); }
          .seam-card.grade-excellent { border-left-color: var(--cyc-white); }
          .seam-card.grade-good { border-left-color: var(--cobalt-light); }
          .seam-card.grade-usable { border-left-color: var(--rose-light); }
          .seam-card.grade-risky { border-left-color: var(--amber-dim); }
          .sc-main { flex: 1; }
          .sc-relation { font-family: var(--font-mono); font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; color: var(--cyc-white-dim); }
          .sc-target { font-family: var(--font-mono); font-size: var(--text-data); font-weight: 500; margin: 2px 0; display: flex; gap: var(--cyc-space-xs); align-items: center; color: var(--cyc-white); }
          .sc-kind { font-family: var(--font-mono); font-size: var(--text-micro); color: var(--cobalt-light); text-transform: uppercase; }
          .sc-meta { font-family: var(--font-mono); font-size: var(--text-micro); font-variant-numeric: tabular-nums; color: var(--cyc-white-dim); display: flex; gap: var(--cyc-space-xs); align-items: center; }
          .sc-commit { background: transparent; border: none; border-radius: 0; color: var(--cyc-white-dim); font-family: var(--font-mono); font-size: var(--text-cue); cursor: pointer; transition: color var(--cyc-duration-fast) var(--cyc-ease); flex-shrink: 0; padding: var(--cyc-space-xs) var(--cyc-space-sm); }
          .sc-commit:hover { color: var(--amber); }
          .sc-actions { display: flex; gap: var(--cyc-space-xs); flex-shrink: 0; }
          .sc-audition { background: transparent; border: none; border-radius: 0; color: var(--cyc-white-dim); font-family: var(--font-mono); font-size: var(--text-cue); cursor: pointer; transition: color var(--cyc-duration-fast) var(--cyc-ease); padding: var(--cyc-space-xs) var(--cyc-space-sm); }
          .sc-audition:hover { color: var(--amber); }
          .sc-audition.active { color: var(--amber); }

          /* ── Cut ribbon — running order, single mono line at floor ── */
          .cut-ribbon { display: flex; align-items: center; gap: var(--cyc-space-xs); padding: var(--cyc-space-sm) 0; background: transparent; border: none; border-radius: 0; margin-bottom: var(--cyc-space-lg); overflow-x: auto; white-space: nowrap; border-top: 1px solid var(--cyc-white-dim); }
          .ribbon-label { font-family: var(--font-mono); font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.14em; color: var(--cyc-white-dim); flex-shrink: 0; }
          .ribbon-empty { font-family: var(--font-mono); color: var(--cyc-white-dim); font-size: var(--text-data); }
          .cut-chip { display: inline-flex; align-items: center; justify-content: center; width: auto; height: auto; border-radius: 0; background: transparent; font-family: var(--font-mono); font-size: var(--text-micro); flex-shrink: 0; cursor: pointer; padding: 0 var(--cyc-space-xs); color: var(--cyc-white-dim); transition: color var(--cyc-duration-fast) var(--cyc-ease); }
          .cut-chip:hover { color: var(--cyc-white); }
          .cut-chip.kind-seam { color: var(--cobalt-light); }
          .cut-chip.kind-segment { color: var(--cyc-white-dim); }
          .cut-chip.kind-feedback { color: var(--amber-dim); }

          /* ── Section grid (used by takes_show ops view, keep minimal) ── */
          .section-grid { display: flex; height: 1px; overflow: hidden; gap: 1px; }
          .section-cell { display: flex; align-items: center; justify-content: center; cursor: pointer; transition: opacity var(--cyc-duration-fast) var(--cyc-ease); }
          .section-cell:hover { opacity: 0.7; }
          .section-kind { font-family: var(--font-mono); font-size: var(--text-micro); text-transform: uppercase; white-space: nowrap; }
          .kind-intro { background: var(--cobalt-deep); }
          .kind-verse { background: var(--cobalt); }
          .kind-chorus { background: var(--rose); }
          .kind-bridge { background: var(--rose-deep); }
          .kind-instrumental { background: var(--cobalt-deep); }
          .kind-outro { background: var(--cyc-black-2); }

          /* ── Reset bar (temporary admin/testing) ── */
          .reset-bar { position: fixed; bottom: 0; right: 0; padding: 8px 12px; z-index: 100; }
          .btn-reset {
            background: transparent; border: 1px solid var(--rose-deep); color: var(--rose-dim);
            font-family: var(--font-mono); font-size: var(--text-micro); text-transform: uppercase;
            letter-spacing: 0.1em; padding: 4px 10px; cursor: pointer; opacity: 0.4;
            transition: opacity var(--cyc-duration-fast) var(--cyc-ease);
          }
          .btn-reset:hover { opacity: 1; color: var(--rose); border-color: var(--rose); }
        CSS
      end
    end
  end
end
