# frozen_string_literal: true

# DIRECTION CONTRACT — Hexagram Player
# THESIS: The cast is a hinge: six lines decide the spread’s shape, and the
# transformed face turns that divination into a playable playlist.
# OWN-WORLD: Night Cyclorama ground and ink, warm paper oracle plates, cobalt
# controls, amber only for the cast act and changing-line worklights.
# STORY: Tune or cast the hexagram, read primary → transformed, then commit the
# spread’s consequences to the wireless.
# FIRST VIEWPORT: two facing oracle plates occupy the left instrument; the
# right rail carries anchor, cast controls, and Generate Playlist.
# FORM: hinged triptych console inside the established Night Cyclorama;
# procedural card grammar adapted from the operator’s hexagram studio.

module Triptych
  module Views
    class HexagramPlayer < Triptych::ApplicationComponent
      def initialize(cast:, anchor_options:, anchor_card:, token:, generated_lane: nil, notice: nil, alert: nil)
        @cast = cast
        @anchor_options = anchor_options
        @anchor_card = anchor_card
        @token = token
        @generated_lane = generated_lane
        @notice = notice
        @alert = alert
      end

      def view_template
        doctype
        html(lang: "en") do
          head do
            title { "Hexagram Audio" }
            meta(charset: "utf-8")
            meta(name: "viewport", content: "width=device-width, initial-scale=1")
            csrf_meta_tags
            csp_meta_tag
            link(rel: "preconnect", href: "https://fonts.googleapis.com")
            link(rel: "preconnect", href: "https://fonts.gstatic.com", crossorigin: true)
            link(rel: "stylesheet", href: "https://fonts.googleapis.com/css2?family=Saira+Stencil+One&family=IBM+Plex+Mono:wght@400;500;600;700&display=swap")
            javascript_importmap_tags
            style { raw(Phlex::SGML::SafeValue.new(css)) }
          end
          body do
            div(class: "hexagram-page") do
              render_nav
              render_masthead
              render_flash
              render_instrument
              render_reading_grid
              render_sequence
            end
          end
        end
      end

      private

      def render_nav
        nav(class: "topnav") do
          a(href: "/trip", class: "brand") { "TRIPTYCH" }
          div(class: "navlinks") do
            a(href: "/trip/playlists") { "Arranger" }
            a(href: "/trip/radio") { "Wireless" }
            a(href: "/trip/readings") { "Readings" }
            a(href: "/trip/tarot") { "Tarot" }
            a(href: "/trip/almanac") { "Almanac" }
            a(href: "/trip/hexagram", class: "active") { "Hexagram" }
          end
        end
      end

      def render_masthead
        header(class: "masthead") do
          div do
            div(class: "kicker") { "Divination player" }
            h1 { "Hexagram Audio" }
            p(class: "lede") do
              "Cast or tune six lines; changing lines choose the spread shape, and the transformed face is dealt into a playable playlist."
            end
          end
          div(class: "cast-readout") do
            span { "primary" }
            strong { hex_label(primary) }
            span { "becomes" }
            strong { hex_label(transformed) }
          end
        end
      end

      def render_flash
        if @notice.present?
          div(class: "flash notice") { @notice }
        elsif @alert.present?
          div(class: "flash alert") { @alert }
        end
      end

      def render_instrument
        section(class: "instrument", aria_label: "Hexagram casting console") do
          div(class: "cast-stage") do
            render_plate(primary, "PRIMARY CAST", changing_lines)
            div(class: "hinge", aria_hidden: true) do
              span
              span
              span
            end
            render_plate(transformed, transformed_label, [])
          end
          render_control_rail
        end
      end

      def render_plate(hexagram, label, changing)
        figure(class: "hex-plate") do
          raw(Phlex::SGML::SafeValue.new(hex_plate_svg(hexagram, label, changing)))
        end
      end

      def render_control_rail
        aside(class: "control-rail") do
          form(action: "/trip/hexagram", method: "get", class: "cast-form") do
            span(class: "panel-label") { "Cast controls" }

            label(for: "anchor_card") { "Anchor card" }
            select(id: "anchor_card", name: "anchor_card") do
              @anchor_options.each do |name|
                option(value: name, selected: (name == @anchor_card)) { name }
              end
            end

            label(for: "seq") { "Primary hexagram" }
            select(id: "seq", name: "seq") do
              WritersRoom::Engines::Divination::IChingData.all.each do |hex|
                option(value: hex[:seq], selected: (hex[:seq] == primary[:seq])) { "#{hex[:seq]} · #{hex[:name]}" }
              end
            end

            fieldset do
              legend { "Changing lines" }
              div(class: "line-toggles") do
                (1..6).each do |line|
                  label(class: "line-toggle") do
                    input(type: "checkbox", name: "changing[]", value: line, checked: changing_lines.include?(line))
                    span { "line #{line}" }
                  end
                end
              end
            end

            div(class: "button-row") do
              button(type: "submit", name: "tune", value: "1", class: "secondary-action") { "Tune cast" }
              button(type: "submit", name: "cast", value: "1", class: "primary-action") { "Cast random" }
            end
          end

          div(class: "generate-panel") do
            if @generated_lane
              div(class: "lane-ready") do
                span(class: "panel-label") { "Playlist materialized" }
                strong { @generated_lane.name }
                span { "#{@generated_lane.items.count} transmissions" }
                a(href: "/trip/radio", class: "wireless-link") { "Open the wireless" }
              end
            else
              span(class: "panel-label") { "Playlist" }
              p { "The selected cast sets the spread template. Generation deals the anchor through those phases and resolves the spread over the profiled catalog." }
              form(action: "/trip/hexagram/playlist", method: "post", data: { turbo: "false" }) do
                input(type: "hidden", name: "authenticity_token", value: @token)
                input(type: "hidden", name: "seq", value: primary[:seq])
                input(type: "hidden", name: "anchor_card", value: @anchor_card)
                changing_lines.each do |line|
                  input(type: "hidden", name: "changing[]", value: line)
                end
                input(type: "hidden", name: "ratings", value: "0")
                label(class: "ratings-toggle") do
                  input(type: "checkbox", name: "ratings", value: "1", checked: true)
                  span { "Honor ratings — favs lock, rejects drop" }
                end
                button(type: "submit", class: "generate-button") { "Generate playlist" }
              end
            end
          end
        end
      end

      def render_reading_grid
        section(class: "reading-grid") do
          section(class: "info-panel") do
            span(class: "panel-label") { "Cast structure" }
            dl do
              info_row("Signature", primary[:signature].chars.join(" "))
              info_row("Upper trigram", primary[:trigram_above])
              info_row("Lower trigram", primary[:trigram_below])
              info_row("Changing", changing_label)
            end
          end
          section(class: "info-panel") do
            span(class: "panel-label") { "Playlist deal" }
            dl do
              info_row("Anchor", @anchor_card)
              info_row("Template", @cast.dig(:template, :name))
              info_row("Phases", Array(@cast.dig(:template, :phases)).map { |phase| phase.to_s.tr("_", " ") }.join(" → "))
              info_row("Transformed", hex_label(transformed))
            end
          end
        end
      end

      def render_sequence
        section(class: "sequence-section") do
          div(class: "section-head") do
            span(class: "panel-label") { "Generated playlist" }
            if @generated_lane
              strong { "#{@generated_lane.items.count} tracks" }
            else
              strong { "waiting for cast" }
            end
          end

          if @generated_lane
            render Triptych::Views::EmbeddedWireless.new(lane: @generated_lane, token: @token, generated_label: "the cast")
          end

          if @generated_lane
            ol(class: "track-list") do
              @generated_lane.items.each do |item|
                snapshot = item.effective_snapshot
                li do
                  div(class: "track-title") do
                    strong { snapshot["title"].presence || item.name }
                    span { format_duration(snapshot["duration_sec"]) }
                  end
                  div(class: "track-meta") do
                    [snapshot["bpm"], snapshot["key"], Array(snapshot["moods"]).first(2).join("/")].compact_blank.join(" · ")
                  end
                end
              end
            end
          else
            p(class: "empty-state") { "Generate a playlist to reveal the spread-resolved sequence. The lane lands in the arranger and the wireless like any other playlist." }
          end
        end
      end

      def info_row(term, value)
        div do
          dt { term }
          dd { value.presence || "—" }
        end
      end

      def primary
        @cast[:primary]
      end

      def transformed
        @cast[:transformed]
      end

      def changing_lines
        @cast[:changing_lines]
      end

      def transformed_label
        primary[:seq] == transformed[:seq] ? "UNCHANGED" : "TRANSFORMED"
      end

      def hex_label(hexagram)
        "#{hexagram[:seq]} · #{hexagram[:name]}"
      end

      def changing_label
        return "none — stable cast" if changing_lines.empty?

        changing_lines.map { |line| "line #{line}" }.join(", ")
      end

      def format_duration(seconds)
        total = seconds.to_i
        return "—" unless total.positive?

        Kernel.format("%d:%02d", total / 60, total % 60)
      end

      def hex_plate_svg(hexagram, label, changing)
        signature = hexagram[:signature].to_s
        parts = []
        escaped_label = ERB::Util.html_escape(label)
        escaped_name = ERB::Util.html_escape("#{hexagram[:seq]} · #{hexagram[:name]}".upcase)
        escaped_trigrams = ERB::Util.html_escape("#{hexagram[:trigram_below]} below · #{hexagram[:trigram_above]} above")

        parts << %(<svg class="hex-svg" viewBox="0 0 300 400" role="img" aria-label="#{escaped_label} hexagram #{escaped_name}">)
        parts << %(<rect width="300" height="400" rx="16" class="paper"/>)
        parts << %(<rect x="14" y="14" width="272" height="372" rx="10" class="plate-frame"/>)
        parts << %(<rect x="19" y="19" width="262" height="362" rx="8" class="plate-frame-inner"/>)
        parts << %(<text x="150" y="45" text-anchor="middle" class="plate-kicker">#{escaped_label}</text>)
        parts << %(<path d="M 54 316 L 54 294 L 78 294 L 84 281 L 98 281 L 103 296 L 120 296 L 124 288 L 132 288 L 136 305 L 161 312 L 192 312 L 212 302 L 230 302 L 235 290 L 249 290 L 253 306 L 262 306 L 262 316 Z" class="mesa"/>)
        parts << %(<circle cx="150" cy="307" r="18" class="ember-glow"/>)
        parts << %(<path d="M 150 299 C 154 305 156 309 150 313 C 144 309 147 305 150 299 Z" class="ember"/>)

        signature.chars.first(6).each_with_index do |line, index|
          y = 254 - (index * 30)
          if line == "1"
            parts << %(<rect x="77" y="#{y}" width="146" height="16" rx="3" class="bar"/>)
          else
            parts << %(<rect x="77" y="#{y}" width="65" height="16" rx="3" class="bar"/>)
            parts << %(<rect x="158" y="#{y}" width="65" height="16" rx="3" class="bar"/>)
          end
          if changing.include?(index + 1)
            parts << %(<circle cx="239" cy="#{y + 8}" r="6" class="changing-dot"/>)
            parts << %(<circle cx="239" cy="#{y + 8}" r="2.5" class="changing-core"/>)
          end
        end

        parts << %(<line x1="45" x2="255" y1="326" y2="326" class="rule"/>)
        parts << %(<text x="150" y="354" text-anchor="middle" class="plate-name">#{escaped_name}</text>)
        parts << %(<text x="150" y="373" text-anchor="middle" class="plate-subtitle">#{escaped_trigrams}</text>)
        parts << %(</svg>)
        parts.join
      end

      def css
        <<~CSS
          :root {
            --cyc-black: #04040a;
            --cyc-black-2: #080914;
            --cobalt-deep: #101a3c;
            --cobalt: #2a3a6f;
            --cobalt-light: #7387d8;
            --rose: #e08aa5;
            --rose-deep: #5b2c46;
            --amber: #ffb45e;
            --cyc-white: #e8f4ff;
            --paper: #ead8b8;
            --paper-deep: #d5b988;
            --paper-ink: #24160f;
            --paper-accent: #c9511e;
          }
          * { box-sizing: border-box; }
          body {
            margin: 0;
            min-height: 100vh;
            color: var(--cyc-white);
            background:
              radial-gradient(circle at 76% 8%, rgba(224, 138, 165, 0.13), transparent 34%),
              linear-gradient(180deg, #05050d 0%, #060714 44%, #101a3c 100%);
            font-family: "IBM Plex Mono", ui-monospace, monospace;
            font-variant-numeric: tabular-nums;
          }
          a { color: inherit; text-decoration: none; }
          .hexagram-page { width: min(1440px, calc(100% - 32px)); margin: 0 auto; padding-bottom: 56px; }
          .topnav {
            display: flex; align-items: center; justify-content: space-between; gap: 24px;
            padding: 18px 0; border-bottom: 1px solid rgba(232,244,255,.16);
          }
          .brand {
            font-family: "Saira Stencil One", Impact, sans-serif;
            letter-spacing: .18em; font-size: 1rem;
          }
          .navlinks { display: flex; gap: 16px; flex-wrap: wrap; }
          .navlinks a {
            font-size: .72rem; text-transform: uppercase; letter-spacing: .14em;
            opacity: .66; transition: opacity .18s ease, color .18s ease;
          }
          .navlinks a:hover, .navlinks a.active { opacity: 1; color: var(--amber); }
          .masthead {
            display: grid; grid-template-columns: minmax(0, 1fr) auto; align-items: end; gap: 32px;
            padding: 42px 0 28px;
          }
          .kicker, .panel-label {
            display: block; font-size: .68rem; font-weight: 700; letter-spacing: .18em;
            text-transform: uppercase; color: var(--amber); margin-bottom: 8px;
          }
          h1 {
            margin: 0; font-family: "Saira Stencil One", Impact, sans-serif;
            font-size: clamp(2.3rem, 6vw, 5rem); line-height: .92; letter-spacing: .08em;
            text-transform: uppercase;
          }
          .lede { max-width: 760px; margin: 14px 0 0; color: rgba(232,244,255,.72); font-size: .86rem; line-height: 1.7; }
          .cast-readout {
            min-width: 230px; padding: 16px; border: 1px solid rgba(232,244,255,.14);
            background: rgba(4,4,10,.45); display: grid; gap: 5px; text-align: right;
          }
          .cast-readout span { font-size: .65rem; letter-spacing: .14em; text-transform: uppercase; opacity: .58; }
          .cast-readout strong { font-size: .82rem; color: var(--cyc-white); }
          .flash { padding: 14px 18px; margin-bottom: 22px; border: 1px solid; font-size: .82rem; }
          .flash.notice { border-color: rgba(255,180,94,.42); color: var(--amber); background: rgba(255,180,94,.08); }
          .flash.alert { border-color: rgba(224,138,165,.48); color: #ffb8ca; background: rgba(91,44,70,.24); }
          .instrument {
            display: grid; grid-template-columns: minmax(0, 1.55fr) minmax(320px, .45fr); gap: 24px;
            align-items: stretch; margin-bottom: 24px;
          }
          .cast-stage {
            position: relative; min-height: 620px; padding: 28px;
            border: 1px solid rgba(232,244,255,.13);
            background:
              radial-gradient(circle at 50% 24%, rgba(255,180,94,.10), transparent 30%),
              linear-gradient(180deg, rgba(16,26,60,.48), rgba(4,4,10,.32));
            display: grid; grid-template-columns: minmax(230px,1fr) 52px minmax(230px,1fr);
            gap: 14px; align-items: center;
          }
          .hex-plate { margin: 0; max-width: 390px; width: 100%; justify-self: center; transition: transform .22s ease; }
          .hex-plate:hover { transform: translateY(-5px); }
          .hex-svg { display: block; width: 100%; height: auto; filter: drop-shadow(0 18px 26px rgba(0,0,0,.48)); }
          .hex-svg .paper { fill: var(--paper); }
          .hex-svg .plate-frame { fill: none; stroke: #a76d39; stroke-width: 1.4; }
          .hex-svg .plate-frame-inner { fill: none; stroke: rgba(36,22,15,.35); stroke-width: .8; }
          .hex-svg .plate-kicker { fill: #8a552d; font: 700 9px "IBM Plex Mono", monospace; letter-spacing: 3px; }
          .hex-svg .bar { fill: #2a170d; }
          .hex-svg .mesa { fill: #9a6537; opacity: .55; }
          .hex-svg .ember-glow { fill: rgba(255,107,43,.18); }
          .hex-svg .ember { fill: var(--paper-accent); }
          .hex-svg .changing-dot { fill: none; stroke: var(--paper-accent); stroke-width: 2; }
          .hex-svg .changing-core { fill: var(--paper-accent); }
          .hex-svg .rule { stroke: #a76d39; stroke-width: 1.2; }
          .hex-svg .plate-name { fill: var(--paper-ink); font: 700 13px "Saira Stencil One", Impact, sans-serif; letter-spacing: 1.2px; }
          .hex-svg .plate-subtitle { fill: rgba(36,22,15,.68); font: 500 8px "IBM Plex Mono", monospace; letter-spacing: .8px; }
          .hinge { display: grid; justify-items: center; gap: 54px; opacity: .85; }
          .hinge span {
            width: 34px; height: 12px; border: 1px solid rgba(255,180,94,.64);
            border-radius: 999px; transform: rotate(90deg); background: rgba(255,180,94,.08);
          }
          .control-rail { display: grid; gap: 18px; align-content: start; }
          .cast-form, .generate-panel, .info-panel, .sequence-section {
            border: 1px solid rgba(232,244,255,.13);
            background: rgba(4,4,10,.48); padding: 20px;
          }
          label, legend { display: block; margin: 14px 0 7px; font-size: .68rem; text-transform: uppercase; letter-spacing: .13em; color: rgba(232,244,255,.62); }
          select {
            width: 100%; appearance: none; border: 1px solid rgba(232,244,255,.18); border-radius: 0;
            background: #070812; color: var(--cyc-white); padding: 11px 34px 11px 11px;
            font: inherit; font-size: .78rem;
            background-image: linear-gradient(45deg, transparent 50%, var(--amber) 50%), linear-gradient(135deg, var(--amber) 50%, transparent 50%);
            background-position: calc(100% - 17px) 52%, calc(100% - 12px) 52%;
            background-size: 5px 5px;
            background-repeat: no-repeat;
          }
          fieldset { border: 0; padding: 0; margin: 0; }
          .line-toggles { display: grid; grid-template-columns: repeat(3, 1fr); gap: 8px; }
          .line-toggle {
            margin: 0; display: flex; align-items: center; gap: 7px; padding: 8px;
            border: 1px solid rgba(232,244,255,.12); color: var(--cyc-white);
            font-size: .66rem; letter-spacing: .08em; cursor: pointer;
          }
          .line-toggle input { accent-color: var(--amber); margin: 0; }
          .button-row { display: grid; grid-template-columns: 1fr 1fr; gap: 10px; margin-top: 18px; }
          button {
            font: inherit; font-size: .72rem; font-weight: 700; letter-spacing: .14em;
            text-transform: uppercase; cursor: pointer; padding: 12px 10px;
          }
          .primary-action, .generate-button { border: 1px solid var(--amber); color: #140d09; background: var(--amber); }
          .secondary-action { border: 1px solid rgba(232,244,255,.18); color: var(--cyc-white); background: transparent; }
          .generate-panel p { margin: 0 0 18px; color: rgba(232,244,255,.72); font-size: .76rem; line-height: 1.65; }
          .generate-button { width: 100%; }
          .ratings-toggle { display: flex; align-items: center; gap: 8px; margin: 0 0 14px; cursor: pointer; text-transform: none; letter-spacing: .02em; color: var(--cyc-white); font-size: .72rem; }
          .ratings-toggle input { accent-color: var(--amber); margin: 0; }
          .lane-ready { display: grid; gap: 8px; }
          .lane-ready strong { font-size: .9rem; line-height: 1.4; }
          .lane-ready > span:not(.panel-label) { font-size: .75rem; color: rgba(232,244,255,.68); }
          .wireless-link { color: var(--amber); font-size: .72rem; text-transform: uppercase; letter-spacing: .14em; margin-top: 4px; }
          .reading-grid { display: grid; grid-template-columns: 1fr 1fr; gap: 24px; margin-bottom: 24px; }
          .info-panel dl { margin: 0; display: grid; gap: 11px; }
          .info-panel dl > div { display: grid; grid-template-columns: 150px 1fr; gap: 14px; }
          .info-panel dt { color: rgba(232,244,255,.52); font-size: .68rem; text-transform: uppercase; letter-spacing: .1em; }
          .info-panel dd { margin: 0; font-size: .78rem; }
          .section-head { display: flex; justify-content: space-between; gap: 16px; align-items: baseline; margin-bottom: 12px; }
          .section-head strong { font-size: .75rem; color: rgba(232,244,255,.72); }
          .track-list { list-style: none; padding: 0; margin: 0; display: grid; gap: 2px; }
          .track-list li { padding: 11px 0; border-bottom: 1px solid rgba(232,244,255,.08); }
          .track-title { display: flex; justify-content: space-between; gap: 20px; font-size: .78rem; }
          .track-title span, .track-meta { color: rgba(232,244,255,.56); font-size: .68rem; }
          .track-meta { margin-top: 4px; }
          .empty-state { margin: 0; color: rgba(232,244,255,.62); font-size: .76rem; line-height: 1.7; }
          @media (max-width: 980px) {
            .masthead, .instrument, .reading-grid { grid-template-columns: 1fr; }
            .cast-readout { text-align: left; }
            .cast-stage { min-height: auto; grid-template-columns: 1fr; }
            .hinge { grid-auto-flow: column; gap: 18px; min-height: 36px; }
            .hinge span { transform: none; }
          }
          @media (max-width: 620px) {
            .hexagram-page { width: min(100% - 20px, 1440px); }
            .cast-stage, .cast-form, .generate-panel, .info-panel, .sequence-section { padding: 16px; }
            .line-toggles { grid-template-columns: 1fr 1fr; }
            .button-row { grid-template-columns: 1fr; }
            .track-title { display: grid; }
          }
        CSS
      end
    end
  end
end
