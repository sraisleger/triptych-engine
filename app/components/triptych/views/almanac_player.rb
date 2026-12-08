# frozen_string_literal: true

# DIRECTION CONTRACT — Cosmological Almanac Player
# THESIS: The date is a tuning instrument: cosmological weather becomes a
# playable radio lane. Refuses the horoscope-article page and the dashboard of
# disconnected cards.
# OWN-WORLD: Night Cyclorama ground, cobalt plotting ink, rose atmospheric
# resonance, amber only for the selected instant and the act of generation.
# Stencil cue lettering plus tabular mono data.
# STORY: Read the sky, inspect the musical consequence, commit it to the wireless.
# FIRST VIEWPORT: a wide timewave plot dominates, crossed by the selected day;
# a narrow tuning plate carries the reading, derived axes, and Generate Lane action.
# FORM: established-world surface extension; observatory chart + radio tuning plate.

module Triptych
  module Views
    class AlmanacPlayer < Triptych::ApplicationComponent
      WIDTH = 960.0
      HEIGHT = 320.0
      PAD_X = 34.0
      PAD_Y = 26.0

      def initialize(date:, result:, chart:, token:, generated_lane: nil, notice: nil, alert: nil)
        @date = date.to_date
        @result = result
        @chart = chart
        @token = token
        @generated_lane = generated_lane
        @notice = notice
        @alert = alert
      end

      def view_template
        doctype
        html(lang: "en") do
          head do
            title { "Timewave Audio" }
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
            div(class: "almanac-page") do
              render_nav
              render_masthead
              render_flash
              render_instrument
              render_resonance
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
            a(href: "/trip/almanac", class: "active") { "Almanac" }
            a(href: "/trip/macro") { "Macrocosm" }
            a(href: "/trip/hexagram") { "Hexagram" }
          end
        end
      end

      def render_masthead
        header(class: "masthead") do
          div do
            div(class: "kicker") { "Cosmological player" }
            h1 { "Timewave Audio" }
            p(class: "lede") do
              "A date is read through astrological age, season, timewave novelty, and day hexagram; the chart's pressure is then turned into a playable playlist."
            end
          end
          form(action: "/trip/almanac", method: "get", class: "date-console") do
            label(for: "date") { "Reading date" }
            div(class: "date-row") do
              input(type: "date", id: "date", name: "date", value: @date.iso8601)
              button(type: "submit") { "Retune" }
            end
            div(class: "date-steps") do
              a(href: almanac_url(@date - 7)) { "−7d" }
              a(href: almanac_url(@date - 1)) { "−1d" }
              a(href: almanac_url(Date.current), class: ("today" unless @date == Date.current)) { "today" }
              a(href: almanac_url(@date + 1)) { "+1d" }
              a(href: almanac_url(@date + 7)) { "+7d" }
            end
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
        section(class: "instrument", aria_label: "Timewave and cosmological tuning") do
          div(class: "chart-shell") do
            div(class: "chart-head") do
              div do
                span(class: "panel-label") { "Timewave plot" }
                strong { "#{@chart[:start_date].strftime('%b %-d, %Y')} → #{@chart[:end_date].strftime('%b %-d, %Y')}" }
              end
              div(class: "chart-readout") do
                span { "novelty #{axes[:novelty_total]}" }
                span { axes[:novelty_trend].to_s }
              end
            end
            render_timewave_chart
            div(class: "reading-grid") do
              render_reading_panel
              render_axes_panel
            end
          end
          render_tuning_plate
        end
      end

      def render_tuning_plate
        aside(class: "tuning-plate") do
          div(class: "plate-section generated-state") do
            if @generated_lane
              div(class: "lane-ready") do
                span(class: "panel-label") { "Playlist materialized" }
                strong { @generated_lane.name }
                span { "#{@generated_lane.items.count} transmissions" }
                a(href: "/trip/radio", class: "wireless-link") { "Open the wireless" }
              end
              render_generated_card
            else
              span(class: "panel-label") { "Generation" }
              h2 { "Tune a playlist" }
              p do
                "The preview sequence is deterministic for this date and catalog state. Materializing it creates a normal radio playlist; it does not disturb existing playlists."
              end
              form(action: "/trip/almanac/lane", method: "post", data: { turbo: "false" }) do
                input(type: "hidden", name: "authenticity_token", value: @token)
                input(type: "hidden", name: "date", value: @date.iso8601)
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

      def render_generated_card
        figure(class: "generated-card") do
          img(
            src: view_context.image_path("cards/TW/virgo.jpeg"),
            alt: "Virgo card artwork standing in for the generated Timewave Audio playlist"
          )
          figcaption do
            span { "playlist card" }
            strong { "Virgo" }
            small { "placeholder correspondence" }
          end
        end
      end

      def render_reading_panel
        section(class: "plate-section reading-panel") do
          span(class: "panel-label") { "Cosmological reading" }
          dl(class: "reading-list") do
            reading_row("Age", "#{age[:sign]} · #{axes[:sign_element]}")
            reading_row("Season", reading.dig(:moderate, :season).to_s)
            reading_row("Day hexagram", hexagram_label)
            reading_row("Novelty hexagram", novelty_hexagram_label)
          end
        end
      end

      def render_axes_panel
        section(class: "plate-section axes-section") do
          span(class: "panel-label") { "Musical axes" }
          dl(class: "axis-list") do
            axis_row("energy", axes[:energy_target])
            axis_row("tempo", "#{axes[:tempo_target]} bpm")
            axis_row("brightness", axes[:brightness_target])
            axis_row("mode", axes[:mode_bias])
          end
          div(class: "mood-line") do
            axes[:mood_words].each { |word| span { word } }
          end
          p(class: "arc") { axes[:phase_arc] }
        end
      end

      def render_timewave_chart
        raw(Phlex::SGML::SafeValue.new(timewave_svg))
        div(class: "wave-legend", aria_label: "Timewave series legend") do
          span(class: "legend-wave canonical") { "continuous novelty" }
          span(class: "legend-wave line") { "melodic wave" }
          span(class: "legend-wave trigram") { "harmonic wave" }
          span(class: "legend-wave hexagram") { "rhythmic wave" }
          span(class: "legend-note") { "component shapes normalized independently" }
        end
      end

      def timewave_svg
        geometry = chart_geometry
        parts = []
        parts << %(<svg class="timewave-chart" viewBox="0 0 #{WIDTH.to_i} #{HEIGHT.to_i}" role="img" aria-label="Timewave novelty and component wave chart centered on #{@date.iso8601}">)
        (0..4).each do |idx|
          y = PAD_Y + (idx * (HEIGHT - (PAD_Y * 2)) / 4.0)
          parts << %(<line x1="#{PAD_X}" x2="#{WIDTH - PAD_X}" y1="#{y.round(2)}" y2="#{y.round(2)}" class="grid-line"></line>)
        end
        parts << %(<polygon points="#{geometry[:area_points]}" class="wave-fill"></polygon>)
        geometry[:component_series].each do |series|
          parts << %(<polyline points="#{series[:points]}" class="component-wave #{series[:key]}"></polyline>)
        end
        parts << %(<polyline points="#{geometry[:line_points]}" class="wave-line"></polyline>)
        geometry[:links].each do |link|
          href = ERB::Util.html_escape(almanac_url(link[:date]))
          label = ERB::Util.html_escape("Retune #{link[:date].iso8601}")
          parts << %(<a href="#{href}" class="chart-hit"><rect x="#{link[:x]}" y="#{PAD_Y}" width="#{link[:width]}" height="#{HEIGHT - (PAD_Y * 2)}"><title>#{label}</title></rect></a>)
        end
        parts << %(<line x1="#{geometry[:marker_x]}" x2="#{geometry[:marker_x]}" y1="#{PAD_Y - 8}" y2="#{HEIGHT - PAD_Y + 8}" class="date-needle"></line>)
        parts << %(<circle cx="#{geometry[:marker_x]}" cy="#{geometry[:marker_y]}" r="5.5" class="date-point"></circle>)
        parts << %(<text x="#{geometry[:marker_x]}" y="18" class="chart-date-label" text-anchor="middle">#{@date.strftime("%Y.%m.%d")}</text>)
        parts << %(</svg>)
        parts.join
      end

      def render_sequence
        transmission_count = @generated_lane ? @generated_lane.items.count : @result[:selections].size

        section(class: "sequence-section") do
          div(class: "section-head") do
            div do
              span(class: "panel-label") { "Generated playlist" }
              h2 { "#{transmission_count} transmissions in the #{axes[:novelty_trend]} current" }
            end
            span(class: "pool-count") { sequence_header_meta }
          end

          if @generated_lane
            render Triptych::Views::EmbeddedWireless.new(lane: @generated_lane, token: @token, generated_label: "KTWV")
          elsif @result[:selections].empty?
            div(class: "empty-state") do
              h3 { "No playable signal" }
              p { "Timewave Audio needs AudioProfiler acoustic data before it can tune a playlist. Import or scan audio first, then return here." }
              a(href: "/audio_profiles") { "Open AudioProfiler" }
            end
          else
            ol(class: "sequence-list") do
              @result[:selections].each_with_index do |selection, idx|
                render_sequence_row(selection, idx)
              end
            end
          end
        end
      end

      def sequence_header_meta
        return "#{@result[:pool_size]} profiled candidates considered" unless @generated_lane

        break_count = generated_schedule.count { |slot| slot[:kind] == "break" }
        return "no approved station voices in the schedule" unless break_count.positive?

        "#{break_count} approved station #{'voice'.pluralize(break_count)} in the schedule"
      end

      def generated_schedule
        @generated_schedule ||= @generated_lane ? Triptych::Radio::Schedule.for(@generated_lane) : []
      end

      def render_sequence_row(selection, idx)
        li(class: "sequence-row") do
          div(class: "seq-number") { Kernel.format("%02d", idx + 1) }
          div(class: "seq-main") do
            div(class: "seq-title-row") do
              strong { selection[:title] }
              span(class: "score") { "fit #{Kernel.format('%.2f', selection[:score])}" }
            end
            div(class: "seq-meta") do
              span { selection[:key].presence || "key —" }
              span { "#{selection[:bpm].round} bpm" }
              span { "energy #{Kernel.format('%.2f', selection[:energy])}" }
              if selection[:matched_moods].any?
                span(class: "matched") { selection[:matched_moods].join(" / ") }
              end
            end
            p(class: "seq-reason") { selection[:reason] }
          end
          div(class: "energy-rail", aria_hidden: "true") do
            span(style: "height: #{(selection[:energy].to_f.clamp(0.04, 1.0) * 100).round}%")
          end
        end
      end

      def render_resonance
        narrative = resonance_narrative
        events = Array(narrative[:events]).first(3)
        hexagram = narrative[:hexagram].to_h
        return if events.empty? && hexagram[:name].blank?

        section(class: "resonance-section") do
          div(class: "resonance-copy") do
            span(class: "panel-label") { "Historical resonance" }
            h2 { resonance_title(events, narrative[:archive_status]) }
            p { narrative[:archive_note] }
          end
          div(class: "resonance-list") do
            if hexagram[:name].present?
              div(class: "resonance-item hex") do
                span { novelty_hexagram_meta(hexagram) }
                strong { novelty_hexagram_label }
                if hexagram[:above].present? && hexagram[:below].present?
                  div(class: "hex-structure") { "#{hexagram[:above]} above · #{hexagram[:below]} below" }
                end
                p(class: "hex-interpretation") { narrative[:interpretation] }
              end
              if narrative[:playlist_backstory].present?
                div(class: "resonance-item backstory") do
                  span { "playlist backstory" }
                  p { narrative[:playlist_backstory] }
                end
              end
            end
            events.each do |event|
              div(class: "resonance-item") do
                span { event_year_label(event) }
                strong { event[:hexagram_name] || event["hexagram_name"] }
                p { event[:event] || event["event"] || event[:description] || event["description"] || event[:name] || event["name"] }
              end
            end
          end
        end
      end

      def resonance_title(events, archive_status)
        return "The day is not isolated" if events.any?
        return "No recorded echo this year" if archive_status == "no_match"

        "The history shelf is empty"
      end

      def event_year_label(event)
        year = event[:year] || event["year"]
        year_end = event[:year_end] || event["year_end"] || year
        return year.to_s if year.to_i == year_end.to_i

        "#{year}–#{year_end}"
      end

      def novelty_hexagram_meta(hexagram)
        parts = ["novelty hexagram"]
        parts << "wave #{hexagram[:timewave_position]}" if hexagram[:timewave_position].present?
        parts << "pressure #{hexagram[:timewave_total]}" if hexagram[:timewave_total].present?
        parts.join(" · ")
      end

      def resonance_narrative
        @resonance_narrative ||= Triptych::Divination::ResonanceNarrative.new(
          reading: reading,
          axes: axes,
          date: @date
        ).call
      end

      def chart_geometry
        points = @chart[:points]
        min = @chart[:min].to_f
        max = @chart[:max].to_f
        inner_w = WIDTH - (PAD_X * 2)
        inner_h = HEIGHT - (PAD_Y * 2)

        coords = normalized_chart_coords(points, :value, min, max)
        component_keys = %i[line trigram hexagram]
        component_series = component_keys.map do |key|
          range = @chart[:series_ranges].to_h[key].to_h
          {
            key: key,
            points: normalized_chart_coords(points, key, range[:min] || 0.0, range[:max] || 1.0).map { |x, y, _point| "#{x},#{y}" }.join(" ")
          }
        end

        center_idx = points.each_index.min_by { |idx| (points[idx][:date] - @date).abs } || 0
        marker = coords[center_idx]
        line_points = coords.map { |x, y, _point| "#{x},#{y}" }.join(" ")
        area_points = "#{PAD_X},#{HEIGHT - PAD_Y} #{line_points} #{WIDTH - PAD_X},#{HEIGHT - PAD_Y}"
        bin_count = 32
        bin_width = inner_w / bin_count
        links = (0...bin_count).map do |idx|
          point_idx = ((idx + 0.5) / bin_count * (points.size - 1)).round
          {
            x: (PAD_X + (idx * bin_width)).round(2),
            width: bin_width.ceil,
            date: points[point_idx][:date]
          }
        end.uniq { |link| link[:date] }

        {
          line_points: line_points,
          area_points: area_points,
          component_series: component_series,
          links: links,
          marker_x: marker[0],
          marker_y: marker[1]
        }
      end

      def normalized_chart_coords(points, key, min, max)
        range = max.to_f - min.to_f
        range = 1.0 if range.abs < 0.0001
        inner_w = WIDTH - (PAD_X * 2)
        inner_h = HEIGHT - (PAD_Y * 2)

        points.each_with_index.map do |point, idx|
          x = PAD_X + (idx.to_f / (points.size - 1) * inner_w)
          normalized = (point[key].to_f - min.to_f) / range
          y = (HEIGHT - PAD_Y) - (normalized * inner_h)
          [x.round(2), y.round(2), point]
        end
      end

      def reading
        @result[:reading]
      end

      def axes
        @result[:axes]
      end

      def age
        reading.dig(:macro, :astrological_age).to_h
      end

      def hexagram_label
        hex = reading.dig(:micro, :hexagram).to_h
        seq = hex[:seq] || hex["seq"]
        name = hex[:name] || hex["name"]
        [seq.presence && "##{seq}", name].compact.join(" ").presence || "—"
      end

      def novelty_hexagram_label
        hex = reading[:novelty_hexagram].to_h
        seq = hex[:hexagram_seq] || hex["hexagram_seq"]
        name = hex[:hexagram_name] || hex["hexagram_name"]
        [seq.presence && "##{seq}", name].compact.join(" ").presence || "—"
      end

      def reading_row(label, value)
        div do
          dt { label }
          dd { value.to_s.presence || "—" }
        end
      end

      def axis_row(label, value)
        div do
          dt { label }
          dd { value.to_s }
        end
      end

      def almanac_url(date)
        "/trip/almanac?date=#{date.to_date.iso8601}"
      end

      def css
        <<~CSS
          * { box-sizing: border-box; margin: 0; padding: 0; }
          :root {
            --cyc-black: #04040a;
            --cyc-deep: #070b18;
            --cobalt: #243969;
            --cobalt-ink: #536fae;
            --cobalt-quiet: #172447;
            --rose: #e08aa5;
            --rose-dim: #9d5870;
            --amber: #ffb45e;
            --amber-ink: #241605;
            --cyc-white: #e8f4ff;
            --text-soft: #aebad4;
            --text-faint: #8290ad;
            --line: rgba(126, 154, 211, 0.26);
            --font-display: 'Saira Stencil One', Impact, sans-serif;
            --font-data: 'IBM Plex Mono', ui-monospace, monospace;
          }
          body {
            min-height: 100vh;
            color: var(--cyc-white);
            font-family: var(--font-data);
            font-size: 13px;
            line-height: 1.5;
            background:
              radial-gradient(ellipse 78% 42% at 50% 0%, rgba(61, 82, 144, 0.32), transparent 68%),
              linear-gradient(180deg, #071026 0%, #070917 38%, var(--cyc-black) 100%);
          }
          button, input { font: inherit; }
          a { color: inherit; }
          .almanac-page { width: min(1220px, calc(100vw - 32px)); margin: 0 auto; padding: 18px 0 72px; }
          .topnav { display: flex; justify-content: space-between; align-items: center; min-height: 44px; border-bottom: 1px solid var(--line); }
          .brand { font-family: var(--font-display); font-size: 11px; letter-spacing: 0.28em; text-decoration: none; color: var(--cyc-white); }
          .navlinks { display: flex; gap: 18px; flex-wrap: wrap; }
          .navlinks a { color: var(--text-soft); font-size: 10px; text-transform: uppercase; letter-spacing: 0.14em; text-decoration: none; padding: 6px 0; }
          .navlinks a:hover, .navlinks a.active { color: var(--amber); }
          .masthead { display: grid; grid-template-columns: minmax(0, 1fr) 330px; gap: 28px; align-items: end; padding: 42px 0 28px; }
          .kicker, .panel-label { color: var(--rose); font-size: 10px; font-weight: 600; letter-spacing: 0.16em; text-transform: uppercase; }
          h1 { font-family: var(--font-display); font-size: clamp(2rem, 5vw, 4.35rem); line-height: 0.95; letter-spacing: 0.13em; text-transform: uppercase; margin-top: 8px; text-wrap: balance; }
          .lede { max-width: 66ch; color: var(--text-soft); margin-top: 16px; font-size: 13px; }
          .date-console { border-top: 1px solid var(--line); padding-top: 14px; }
          .date-console label { display: block; color: var(--text-soft); font-size: 10px; text-transform: uppercase; letter-spacing: 0.14em; margin-bottom: 8px; }
          .date-row { display: flex; gap: 8px; }
          .date-row input { min-width: 0; flex: 1; color: var(--cyc-white); background: rgba(4, 4, 10, 0.48); border: 0; border-bottom: 1px solid var(--cobalt-ink); padding: 9px 8px; color-scheme: dark; }
          .date-row input:focus { outline: none; border-bottom-color: var(--amber); }
          .date-row button, .generate-button { border: 0; cursor: pointer; color: var(--amber-ink); background: var(--amber); font-weight: 700; text-transform: uppercase; letter-spacing: 0.08em; padding: 9px 13px; }
          .date-row button:hover, .generate-button:hover { background: #ffc983; }
          .date-row button:focus-visible, .generate-button:focus-visible, .wireless-link:focus-visible, .empty-state a:focus-visible { outline: 2px solid var(--cyc-white); outline-offset: 3px; }
          .date-steps { display: flex; gap: 10px; margin-top: 9px; }
          .date-steps a { color: var(--text-soft); font-size: 10px; text-decoration: none; border-bottom: 1px solid transparent; }
          .date-steps a:hover, .date-steps .today { color: var(--amber); border-bottom-color: var(--amber); }
          .flash { margin: 0 0 16px; padding: 12px 14px; border-left: 2px solid var(--amber); background: rgba(255, 180, 94, 0.1); color: #ffd7a3; }
          .flash.alert { border-left-color: var(--rose); background: rgba(224, 138, 165, 0.1); color: #f1b6c9; }
          .instrument { display: grid; grid-template-columns: minmax(0, 1fr) 330px; gap: 24px; align-items: stretch; }
          .chart-shell { min-width: 0; border-top: 1px solid var(--line); border-bottom: 1px solid var(--line); padding: 16px 0 10px; background: linear-gradient(180deg, rgba(36, 57, 105, 0.12), rgba(4, 4, 10, 0.12)); }
          .chart-head { display: flex; justify-content: space-between; gap: 18px; align-items: baseline; padding: 0 12px; }
          .chart-head strong { display: block; margin-top: 4px; font-size: 11px; color: var(--cyc-white); font-weight: 500; }
          .chart-readout { display: flex; gap: 10px; color: var(--amber); font-size: 10px; text-transform: uppercase; letter-spacing: 0.12em; white-space: nowrap; }
          .timewave-chart { display: block; width: 100%; height: clamp(240px, 34vw, 390px); margin-top: 8px; }
          .grid-line { stroke: rgba(126, 154, 211, 0.18); stroke-width: 1; }
          .wave-fill { fill: rgba(83, 111, 174, 0.12); }
          .wave-line { fill: none; stroke: var(--cyc-white); stroke-width: 2.2; stroke-linejoin: round; stroke-linecap: round; filter: drop-shadow(0 0 7px rgba(83, 111, 174, 0.8)); }
          .component-wave { fill: none; stroke-width: 1.25; stroke-linejoin: round; stroke-linecap: round; opacity: 0.78; }
          .component-wave.line { stroke: #83d0bf; stroke-dasharray: 2 4; }
          .component-wave.trigram { stroke: #7e9ad3; stroke-dasharray: 7 4; }
          .component-wave.hexagram { stroke: var(--rose); }
          .wave-legend { display: flex; flex-wrap: wrap; gap: 7px 14px; align-items: center; padding: 2px 12px 8px; color: var(--text-faint); font-size: 9px; text-transform: uppercase; letter-spacing: 0.1em; }
          .legend-wave { display: inline-flex; align-items: center; gap: 5px; }
          .legend-wave::before { content: ""; width: 18px; border-top: 2px solid currentColor; }
          .legend-wave.canonical { color: var(--cyc-white); }
          .legend-wave.line { color: #83d0bf; }
          .legend-wave.trigram { color: #7e9ad3; }
          .legend-wave.hexagram { color: var(--rose); }
          .legend-note { margin-left: auto; letter-spacing: 0.06em; text-transform: none; }
          .date-needle { stroke: var(--amber); stroke-width: 1.5; stroke-dasharray: 4 5; }
          .date-point { fill: var(--amber); stroke: var(--cyc-black); stroke-width: 2; filter: drop-shadow(0 0 8px rgba(255, 180, 94, 0.95)); }
          .chart-date-label { fill: var(--amber); font-family: var(--font-data); font-size: 11px; font-weight: 700; letter-spacing: 0.12em; }
          .chart-hit rect { fill: transparent; cursor: pointer; }
          .chart-hit:hover rect { fill: rgba(255, 180, 94, 0.08); }
          .reading-grid { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 24px; margin-top: 8px; padding: 0 12px 8px; border-top: 1px solid rgba(126, 154, 211, 0.16); }
          .reading-grid .plate-section { padding: 14px 0 6px; border-bottom: 0; }
          .tuning-plate { display: flex; flex-direction: column; gap: 22px; border-top: 1px solid var(--line); padding-top: 16px; }
          .plate-section { padding-bottom: 18px; border-bottom: 1px solid var(--line); }
          .plate-section h2 { font-family: var(--font-display); font-size: 1.2rem; letter-spacing: 0.16em; text-transform: uppercase; margin: 7px 0 9px; }
          .plate-section p { color: var(--text-soft); font-size: 12px; margin-bottom: 14px; }
          .generate-button { width: 100%; min-height: 44px; }
          .ratings-toggle { display: flex; align-items: center; gap: 8px; margin: 0 0 12px; cursor: pointer; font-size: 11px; color: var(--text-soft); }
          .ratings-toggle input { accent-color: var(--amber); margin: 0; }
          .lane-ready { display: grid; gap: 7px; }
          .lane-ready strong { font-family: var(--font-display); font-size: 1.1rem; letter-spacing: 0.12em; text-transform: uppercase; }
          .lane-ready span:not(.panel-label) { color: var(--text-soft); font-size: 11px; }
          .wireless-link { display: inline-flex; justify-content: center; margin-top: 7px; padding: 10px 12px; color: var(--amber-ink); background: var(--amber); text-decoration: none; text-transform: uppercase; letter-spacing: 0.08em; font-weight: 700; }
          .generated-card { margin-top: 20px; border: 1px solid rgba(126, 154, 211, 0.34); background: rgba(4, 4, 10, 0.32); box-shadow: 0 0 34px rgba(224, 138, 165, 0.12); }
          .generated-card img { display: block; width: 100%; height: auto; filter: saturate(0.94) contrast(1.03); }
          .generated-card figcaption { display: grid; grid-template-columns: 1fr auto; gap: 2px 10px; align-items: baseline; padding: 10px 11px 11px; border-top: 1px solid rgba(126, 154, 211, 0.28); }
          .generated-card figcaption span { grid-column: 1 / -1; color: var(--rose); font-size: 9px; font-weight: 600; letter-spacing: 0.14em; text-transform: uppercase; }
          .generated-card figcaption strong { font-family: var(--font-display); font-size: 0.95rem; letter-spacing: 0.13em; text-transform: uppercase; font-weight: 400; }
          .generated-card figcaption small { color: var(--text-faint); font-size: 9px; text-transform: uppercase; letter-spacing: 0.08em; text-align: right; }
          .reading-list, .axis-list { display: grid; gap: 8px; margin-top: 10px; }
          .reading-list div, .axis-list div { display: grid; grid-template-columns: 118px 1fr; gap: 10px; align-items: baseline; }
          dt { color: var(--text-faint); font-size: 10px; text-transform: uppercase; letter-spacing: 0.12em; }
          dd { color: var(--cyc-white); font-variant-numeric: tabular-nums; }
          .axis-list dd { color: var(--amber); }
          .mood-line { display: flex; flex-wrap: wrap; gap: 6px; margin-top: 12px; }
          .mood-line span { color: #f0b5c7; border: 1px solid rgba(224, 138, 165, 0.32); padding: 3px 6px; font-size: 10px; }
          .arc { margin-top: 12px; color: var(--text-soft); font-size: 11px; }
          .sequence-section { margin-top: 48px; }
          .section-head { display: flex; justify-content: space-between; align-items: end; gap: 20px; border-bottom: 1px solid var(--line); padding-bottom: 12px; }
          .section-head h2 { font-family: var(--font-display); font-size: clamp(1.25rem, 2.5vw, 2rem); letter-spacing: 0.14em; text-transform: uppercase; margin-top: 6px; }
          .pool-count { color: var(--text-soft); font-size: 10px; text-transform: uppercase; letter-spacing: 0.12em; white-space: nowrap; }
          .sequence-list { list-style: none; }
          .sequence-row { display: grid; grid-template-columns: 48px minmax(0, 1fr) 18px; gap: 16px; align-items: stretch; padding: 15px 0; border-bottom: 1px solid rgba(126, 154, 211, 0.16); }
          .seq-number { color: var(--rose); font-family: var(--font-display); font-size: 1.3rem; line-height: 1; padding-top: 3px; }
          .seq-title-row { display: flex; justify-content: space-between; gap: 16px; align-items: baseline; }
          .seq-title-row strong { font-family: var(--font-display); font-size: 1rem; letter-spacing: 0.11em; text-transform: uppercase; font-weight: 400; }
          .score { color: var(--amber); font-size: 10px; white-space: nowrap; }
          .seq-meta { display: flex; flex-wrap: wrap; gap: 8px 14px; color: var(--text-soft); font-size: 10px; margin-top: 5px; font-variant-numeric: tabular-nums; }
          .seq-meta .matched { color: #f0b5c7; }
          .seq-reason { color: var(--text-faint); font-size: 10px; margin-top: 5px; }
          .energy-rail { position: relative; width: 4px; justify-self: end; background: rgba(83, 111, 174, 0.2); }
          .energy-rail span { position: absolute; bottom: 0; width: 100%; background: linear-gradient(180deg, var(--amber), var(--rose)); }
          .empty-state { padding: 42px 0; max-width: 520px; }
          .empty-state h3 { font-family: var(--font-display); font-size: 1.3rem; letter-spacing: 0.13em; text-transform: uppercase; }
          .empty-state p { color: var(--text-soft); margin: 10px 0 16px; }
          .empty-state a { color: var(--amber-ink); background: var(--amber); padding: 9px 12px; text-decoration: none; text-transform: uppercase; letter-spacing: 0.08em; font-weight: 700; }
          .resonance-section { display: grid; grid-template-columns: 280px minmax(0, 1fr); gap: 32px; margin-top: 52px; padding-top: 20px; border-top: 1px solid var(--line); }
          .resonance-copy h2 { font-family: var(--font-display); font-size: 1.35rem; letter-spacing: 0.14em; text-transform: uppercase; margin-top: 6px; }
          .resonance-copy p { color: var(--text-soft); margin-top: 10px; font-size: 11px; }
          .resonance-list { display: grid; gap: 12px; }
          .resonance-item { border-left: 1px solid rgba(224, 138, 165, 0.45); padding-left: 14px; }
          .resonance-item span { display: block; color: var(--amber); font-size: 10px; text-transform: uppercase; letter-spacing: 0.12em; }
          .resonance-item strong { display: block; margin-top: 2px; font-size: 12px; }
          .resonance-item p { color: var(--text-soft); font-size: 11px; margin-top: 3px; }
          .resonance-item .hex-structure { color: var(--rose); font-size: 10px; letter-spacing: 0.08em; margin-top: 5px; text-transform: uppercase; }
          .resonance-item .hex-interpretation { max-width: 72ch; line-height: 1.55; }
          .resonance-item.backstory { border-left-color: rgba(255, 180, 94, 0.52); }
          .resonance-item.backstory p { max-width: 72ch; color: #c6d0e4; line-height: 1.55; }
          @media (max-width: 900px) {
            .masthead, .instrument, .resonance-section { grid-template-columns: 1fr; }
            .date-console { max-width: 430px; }
            .reading-grid { grid-template-columns: 1fr; }
            .tuning-plate { max-width: 430px; }
            .generated-card { max-width: 330px; }
          }
          @media (max-width: 620px) {
            .almanac-page { width: min(100vw - 20px, 1220px); padding-top: 10px; }
            .masthead { padding-top: 28px; }
            .chart-head, .section-head, .seq-title-row { flex-direction: column; align-items: flex-start; gap: 5px; }
            .chart-readout, .pool-count { white-space: normal; }
            .sequence-row { grid-template-columns: 34px minmax(0, 1fr) 12px; gap: 10px; }
          }
          @media (prefers-reduced-motion: no-preference) {
            .date-point { animation: pulse 2.8s ease-out infinite; }
            @keyframes pulse { 0%, 100% { opacity: 1; } 50% { opacity: 0.58; } }
          }
        CSS
      end
    end
  end
end
