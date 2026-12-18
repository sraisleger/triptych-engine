module Triptych
  module Views
    # /trip/playlists — parallel playlist arranger. Candidate pool of
    # AudioProfiler-profiled multiplex tracks on the left; playlist lanes
    # side-by-side on the right. Drag cards pool→lane to add, lane→lane to
    # move, within-lane to reorder. Night Cyclorama tokens at view level;
    # interaction lives in playlist_arranger_controller.js (Stimulus).
    class PlaylistArranger < Triptych::ApplicationComponent
      def initialize(lanes:, pool:, facets:, filters:, token:, notice: nil, vocabulary: [], assignments: {}, feed_status: {}, highlight_profile_id: nil)
        @lanes = lanes
        @pool = pool
        @facets = facets
        @filters = filters
        @token = token
        @notice = notice
        @vocabulary = vocabulary
        @assignments = assignments
        @feed_status = feed_status || {}
        @highlight_profile_id = highlight_profile_id ? highlight_profile_id.to_i : 0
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
        title { "Triptych — Parallel Playlists" }
        meta(name: "viewport", content: "width=device-width, initial-scale=1")
        link(rel: "preconnect", href: "https://fonts.googleapis.com")
        link(rel: "preconnect", href: "https://fonts.gstatic.com", crossorigin: true)
        link(rel: "stylesheet", href: "https://fonts.googleapis.com/css2?family=Saira+Stencil+One&family=IBM+Plex+Mono:wght@400;500;600&display=swap")
        style { raw(Phlex::SGML::SafeValue.new(css)) }
        javascript_importmap_tags
      end

      def render_body
        div(class: "arranger", data_controller: "playlist-arranger",
            data_playlist_arranger_token_value: @token) do
          header(class: "topbar") do
            h1 { "Parallel Playlists" }
            nav do
              a(href: "/trip") { "Spread" }
              a(href: "/trip/albums") { "Shelf" }
              a(href: "/trip/catalog") { "Catalog" }
              a(href: "/trip/almanac") { "Almanac" }
              a(href: "/trip/hexagram") { "Hexagram" }
              a(href: "/trip/radio") { "Wireless" }
              a(href: "/trip/lab") { "Lab" }
            end
          end

          div(class: "flash notice", data_playlist_arranger_target: "flash") { @notice } if @notice

          render_filters

          div(class: "stage") do
            render_pool
            render_lanes
          end

          render_transport
        end
      end

      # ----- filter bar (GET form — server-side pool filtering) -----

      def render_filters
        form(class: "filterbar", method: "get", action: "/trip/playlists") do
          input(type: "search", name: "q", value: @filters[:q], placeholder: "search title / file…",
                class: "f-input f-search")
          select(name: "key", class: "f-input") do
            option(value: "") { "any key" }
            @facets[:keys].each do |k|
              option(value: k, selected: @filters[:key] == k) { k }
            end
          end
          select(name: "genre", class: "f-input") do
            option(value: "") { "any genre" }
            @facets[:genres].each do |g|
              option(value: g, selected: @filters[:genre] == g) { g }
            end
          end
          select(name: "mood", class: "f-input") do
            option(value: "") { "any mood" }
            @facets[:moods].each do |m|
              option(value: m, selected: @filters[:mood] == m) { m }
            end
          end
          select(name: "energy", class: "f-input") do
            option(value: "") { "any energy" }
            %w[low mid high].each do |e|
              option(value: e, selected: @filters[:energy] == e) { "#{e} energy" }
            end
          end
          input(type: "number", name: "bpm_min", value: @filters[:bpm_min], placeholder: "bpm≥", class: "f-input f-bpm", min: 40, max: 220)
          input(type: "number", name: "bpm_max", value: @filters[:bpm_max], placeholder: "bpm≤", class: "f-input f-bpm", min: 40, max: 220)
          select(name: "sort", class: "f-input") do
            { "title" => "by song", "bpm" => "by bpm", "energy" => "by energy",
              "key" => "by key", "duration" => "by duration" }.each do |v, label|
              option(value: v, selected: @filters[:sort] == v) { label }
            end
          end
          button(type: "submit", class: "btn primary") { "Filter" }
          label(class: "excl-toggle", title: "When on (default), a track can live in only one lane at a time — adding it elsewhere moves it. Turn off to allow duplicates across lanes.") do
            input(type: "checkbox", data_playlist_arranger_target: "exclusiveToggle",
                  data_action: "change->playlist-arranger#toggleExclusive", checked: true)
            plain " exclusive"
          end
          span(class: "color-legend", title: "Card colors derive from tags: identical tag sets share exact hues, overlapping sets land nearby on the color wheel. Edge stripe: vocalist gender (rose female, sky male, violet mixed).") { "◐ color = style cluster · stripe = vocal" }
          if @filters.values.any? { |v| v.present? && v != "title" }
            a(href: "/trip/playlists", class: "btn ghost") { "reset" }
          end
        end
      end

      # ----- pool -----

      def render_pool
        aside(class: "pool") do
          div(class: "pool-head") do
            span(class: "pool-title") { "Candidate Pool" }
            span(class: "pool-count") { "#{@pool.size} tracks" }
          end
          if @pool.empty?
            div(class: "pool-empty") do
              plain "No profiled tracks match these filters. "
              a(href: "/audio_profiles") { "Open AudioProfiler scan status →" }
              p(class: "feed-hint") do
                if @feed_status[:autoscan_enabled]
                  plain "Feed autoscan is on here in low-memory mode: opening this page requests one scan at most every 2 minutes. New drops appear after intake plus free acoustic analysis."
                else
                  plain "Feed autoscan is off here, or Solid Queue recurring scans are already handling intake. New drops appear after intake plus free acoustic analysis; use AudioProfiler for scan status or a manual scan."
                end
              end
              if @feed_status[:last_scan_finished_at]
                p(class: "feed-hint dim") { "Last feed scan: #{@feed_status[:last_scan_finished_at].utc.strftime('%Y-%m-%d %H:%M UTC')}" }
              end
            end
          end
          div(class: "pool-list") do
            @pool.each { |profile| render_pool_card(profile) }
          end
        end
      end

      def render_pool_card(profile)
        ac = profile.acoustic_data.to_h
        sem = profile.semantic_data.to_h
        genres = Array(sem["primary_genres"]).first(2).join(" · ")
        moods = Array(sem["moods"]).first(3).join(" · ")
        gender = sem.dig("vocal_profile", "gender")

        tag_style = Triptych::TagColors.card_style(
          genres: sem["primary_genres"], moods: sem["moods"], vocabulary: @vocabulary
        )
        assigned_lanes = @assignments[profile.id] || []

        highlighted = @highlight_profile_id.positive? && @highlight_profile_id == profile.id
        div(id: "pool-profile-#{profile.id}",
            class: "card pool-card#{gender_class(gender)}#{assigned_lanes.any? ? ' in-lane' : ''}#{highlighted ? ' linked-highlight' : ''}", draggable: "true",
            style: tag_style,
            data_action: "dragstart->playlist-arranger#poolDragStart click->playlist-arranger#selectPoolCard",
            data_tag_style: tag_style,
            data_gender_class: gender_class(gender),
            data_audio_profile_id: profile.id,
            data_file_path: profile.file_path,
            data_stream_url: stream_url_for(profile.file_path),
            data_title: profile.title,
            data_bpm: ac["bpm"], data_key: ac["key"], data_energy: ac["energy"],
            data_duration: ac["duration_sec"],
            data_genres: genres, data_moods: moods, data_gender: gender) do
          div(class: "card-top") do
            button(class: "play-btn", type: "button",
                   data_action: "click->playlist-arranger#preview",
                   data_stream_url: stream_url_for(profile.file_path),
                   data_audio_profile_id: profile.id,
                   data_title: profile.title) { "▶" }
            div(class: "card-id") do
              div(class: "card-title") { profile.title.to_s }
              div(class: "card-sub") { File.basename(profile.file_path.to_s) }
            end
            a(href: "/audio_profiles/#{profile.id}", class: "profile-link", draggable: "false",
              title: "Open in AudioProfiler", aria_label: "Open #{profile.title} in AudioProfiler") do
              raw(Phlex::SGML::SafeValue.new(icon_audio_profile))
            end
          end
          div(class: "chips") do
            span(class: "chip amber") { "#{ac['bpm'].to_f.round} bpm" } if ac["bpm"]
            span(class: "chip") { ac["key"].to_s.sub(" minor", "m").sub(" major", "") } if ac["key"]
            if ac["energy"]
              energy_percent = (ac["energy"].to_f * 100).round
              span(class: "chip", title: "energy", aria_label: "energy #{energy_percent} percent") { "#{energy_percent}%" }
            end
            span(class: "chip violet") { gender } if gender.present? && gender != "unknown"
          end
          div(class: "card-tags") { [genres, moods].reject(&:empty?).join(" — ") }
          if assigned_lanes.any?
            div(class: "assigned-badge", data_assignment_badge: true) do
              "in lane#{assigned_lanes.size > 1 ? 's' : ''} #{assigned_lanes.size}"
            end
          end
        end
      end

      # ----- lanes -----

      def render_lanes
        section(class: "lanes", data_playlist_arranger_target: "lanes") do
          if @lanes.empty?
            div(class: "lanes-empty", data_playlist_arranger_target: "lanesEmpty") do
              p(class: "lanes-empty-title") { "No lanes yet" }
              p(class: "hint") { "Lanes are parallel playlists — variations you build side-by-side from the same pool. Make two or three and compare sequencing as you go." }
              button(class: "btn primary big", type: "button",
                     data_action: "click->playlist-arranger#addLane") { "+ open first lane" }
            end
          end
          @lanes.each { |entry| render_lane(entry[:lane], entry[:items]) }
          unless @lanes.empty?
            button(class: "lane-add", type: "button",
                   data_action: "click->playlist-arranger#addLane") { "+ lane" }
          end
        end
      end

      def render_lane(lane, items)
        article(class: "lane", data_lane_id: lane.id, data_playlist_arranger_target: "lane") do
          header(class: "lane-head") do
            input(class: "lane-name", value: lane.name, data_action: "change->playlist-arranger#renameLane",
                  data_lane_id: lane.id, maxlength: 60, placeholder: "Lane name (STN)",
                  title: "Add a station suffix like (MT) or (WXMP); the radio buttons use the parenthesized call sign.")
            div(class: "lane-meta") do
              span(class: "lane-count", data_playlist_arranger_target: "laneCount") { "#{items.size} tracks" }
              span(class: "lane-duration") { fmt_duration(lane.total_duration) }
              button(class: "lane-delete", type: "button", title: "delete lane",
                     data_action: "click->playlist-arranger#deleteLane",
                     data_lane_id: lane.id) { "×" }
            end
          end
          div(class: "lane-items", data_lane_id: lane.id,
              data_action: "dragover->playlist-arranger#dragOver drop->playlist-arranger#drop dragleave->playlist-arranger#dragLeave") do
            items.each { |item| render_lane_card(item) }
          end
        end
      end

      def render_lane_card(item)
        snap = item.effective_snapshot
        genres = snap["genres"]
        moods = snap["moods"]
        gender = snap["vocal_gender"]
        tag_style = Triptych::TagColors.card_style(
          genres: genres, moods: moods, vocabulary: @vocabulary
        )
        div(class: "card lane-card#{gender_class(gender)}", draggable: "true",
            style: tag_style,
            data_action: "dragstart->playlist-arranger#laneDragStart click->playlist-arranger#selectLaneCard",
            data_item_id: item.id,
            data_stream_url: item.stream_url,
            data_audio_profile_id: item.audio_profile_id,
            data_title: snap["title"]) do
          div(class: "card-top") do
            span(class: "lane-pos") { item.seq.to_s }
            button(class: "play-btn", type: "button",
                   data_action: "click->playlist-arranger#preview",
                   data_stream_url: item.stream_url,
                   data_audio_profile_id: item.audio_profile_id,
                   data_title: snap["title"]) { "▶" }
            div(class: "card-id") do
              div(class: "card-title") { snap["title"].to_s }
              div(class: "card-sub") do
                "#{snap['bpm'].to_f.round} bpm · #{snap['key'].to_s.sub(' minor', 'm').sub(' major', '')} · #{fmt_duration(snap['duration_sec'].to_f)}"
              end
            end
            button(class: "remove-btn", type: "button", title: "remove",
                   data_action: "click->playlist-arranger#removeItem",
                   data_item_id: item.id) { "×" }
          end
        end
      end

      # ----- transport -----

      def render_transport
        div(class: "transport", data_playlist_arranger_target: "transport", hidden: true) do
          audio(data_playlist_arranger_target: "audio", preload: "metadata")
          button(class: "transport-toggle", type: "button",
                 data_action: "click->playlist-arranger#togglePlay",
                 data_playlist_arranger_target: "toggle") { "⏸" }
          div(class: "transport-info") do
            div(class: "transport-title", data_playlist_arranger_target: "nowPlaying") { "" }
            div(class: "seek-block") do
              div(class: "seek-wrap", data_playlist_arranger_target: "seekWrap") do
                img(class: "seek-waveform", alt: "", hidden: true,
                    data_playlist_arranger_target: "waveform",
                    data_action: "load->playlist-arranger#waveformLoaded error->playlist-arranger#waveformMissing")
                div(class: "seek-fill", data_playlist_arranger_target: "seekFill")
                div(class: "seek-playhead", data_playlist_arranger_target: "playhead")
                input(type: "range", min: 0, max: 1000, step: 1, value: 0,
                      class: "seek-input", aria_label: "Seek preview playback",
                      data_playlist_arranger_target: "seek",
                      data_action: "input->playlist-arranger#seek")
              end
              div(class: "timecode-row") do
                span(data_playlist_arranger_target: "currentTime") { "0:00" }
                span(data_playlist_arranger_target: "duration") { "0:00" }
              end
            end
            div(class: "transport-hint") { "preview — drag the waveform to move the playhead" }
          end
          button(class: "transport-close", type: "button",
                 data_action: "click->playlist-arranger#stopPreview") { "×" }
        end
      end

      # ----- helpers -----

      def icon_audio_profile
        '<svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true" focusable="false"><path d="M4 10v4"/><path d="M8 6v12"/><path d="M12 9v6"/><path d="M16 4v16"/><path d="M20 10v4"/></svg>'
      end

      # Left-edge stripe as a gender at-a-glance signal: rose for female,
      # sky for male, violet for mixed/androgynous, nothing for unknown.
      def gender_class(gender)
        case gender.to_s
        when "female" then " g-female"
        when "male" then " g-male"
        when "mixed", "androgynous" then " g-mixed"
        else ""
        end
      end

      def stream_url_for(file_path)
        path = file_path.to_s.sub(%r{\Apublic/}, "")
        "/" + path.split("/").map { |seg| ERB::Util.url_encode(seg) }.join("/")
      end

      def fmt_duration(sec)
        return "0:00" unless sec && sec.positive?
        m = (sec / 60).floor
        s = (sec % 60).round
        "#{m}:#{s.to_s.rjust(2, '0')}"
      end

      def css
        <<~CSS
          :root {
            --cyc-black: #04040a;
            --cobalt-deep: #101a3c;
            --cobalt: #2a3a6f;
            --rose-deep: #33204a;
            --rose: #5b2c46;
            --rose-light: #e08aa5;
            --amber: #ffb45e;
            --amber-dim: #8a6233;
            --violet: #a78bfa;
            --cyc-white: #e8f4ff;
            --cyc-white-dim: rgba(232, 244, 255, 0.42);
            --cyc-night: linear-gradient(to top, #04040a 0%, #060714 100%);
            --font-display: 'Saira Stencil One', Impact, sans-serif;
            --font-mono: 'IBM Plex Mono', ui-monospace, 'SF Mono', monospace;
          }
          * { margin: 0; padding: 0; box-sizing: border-box; }
          body { font-family: var(--font-mono); background: var(--cyc-night); color: var(--cyc-white); font-size: 0.6875rem; line-height: 1.5; min-height: 100vh; }
          .arranger { min-height: 100vh; padding: 24px 28px 126px; }

          .topbar { display: flex; justify-content: space-between; align-items: baseline; gap: 24px; padding-bottom: 16px; border-bottom: 1px solid var(--cyc-white-dim); margin-bottom: 16px; }
          h1 { font-family: var(--font-display); font-size: clamp(1.5rem, 4vw, 2rem); letter-spacing: 0.14em; text-transform: uppercase; }
          nav { display: flex; gap: 16px; }
          nav a { color: var(--cyc-white-dim); text-decoration: none; font-size: 0.75rem; text-transform: uppercase; letter-spacing: 0.12em; }
          nav a:hover { color: var(--amber); }

          .flash.notice { padding: 8px 16px; margin-bottom: 12px; font-size: 0.75rem; border: 1px solid var(--cobalt); color: var(--amber); background: rgba(255,180,94,0.06); }

          /* filterbar */
          .filterbar { display: flex; flex-wrap: wrap; gap: 8px; align-items: center; margin-bottom: 20px; padding: 12px; border: 1px solid rgba(232,244,255,0.14); background: rgba(232,244,255,0.02); }
          .f-input { background: rgba(232,244,255,0.06); border: 1px solid rgba(232,244,255,0.22); color: var(--cyc-white); font-family: var(--font-mono); font-size: 0.6875rem; padding: 5px 8px; }
          .f-input:focus { outline: none; border-color: var(--amber); }
          .f-search { width: 200px; }
          .f-bpm { width: 64px; }
          select.f-input { max-width: 150px; }
          .btn { background: rgba(232,244,255,0.06); border: 1px solid rgba(232,244,255,0.28); color: var(--cyc-white); font-family: var(--font-mono); font-size: 0.6875rem; text-transform: uppercase; letter-spacing: 0.1em; padding: 6px 14px; cursor: pointer; text-decoration: none; transition: all 200ms; }
          .btn:hover { border-color: var(--amber); color: var(--amber); }
          .btn.primary { background: var(--amber); border-color: var(--amber); color: #04040a; font-weight: 600; }
          .btn.primary:hover { background: #ffc87e; color: #04040a; }
          .btn.ghost { border-color: transparent; color: var(--cyc-white-dim); }
          .btn.big { padding: 10px 22px; font-size: 0.75rem; }

          /* stage layout */
          .stage { display: grid; grid-template-columns: 340px 1fr; gap: 20px; align-items: start; }

          /* pool */
          .pool { border: 1px solid rgba(232,244,255,0.14); background: rgba(232,244,255,0.02); max-height: calc(100vh - 220px); display: flex; flex-direction: column; position: sticky; top: 16px; }
          .pool-head { display: flex; justify-content: space-between; align-items: baseline; padding: 10px 14px; border-bottom: 1px solid rgba(232,244,255,0.14); }
          .pool-title { font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; color: var(--cyc-white-dim); }
          .pool-count { color: var(--amber); font-size: 0.625rem; }
          .pool-list { overflow-y: auto; padding: 8px; display: flex; flex-direction: column; gap: 6px; scrollbar-width: none; }
          .pool-list::-webkit-scrollbar { width: 0; height: 0; display: none; }
          .pool-empty { padding: 24px 14px; color: var(--cyc-white-dim); }
          .pool-empty a { color: var(--amber); }
          .feed-hint { margin-top: 12px; font-size: 0.625rem; line-height: 1.5; color: var(--cyc-white-dim); }
          .feed-hint.dim { opacity: 0.7; }

          /* cards */
          .card { border: 1px solid rgba(232,244,255,0.16); background: rgba(16,26,60,0.35); padding: 8px 10px; cursor: grab; transition: border-color 200ms, background 200ms, opacity 200ms; }
          .card:hover { border-color: var(--amber); background: rgba(16,26,60,0.55); }
          .card.dragging { opacity: 0.35; cursor: grabbing; }
          .pool-card.in-lane { opacity: 0.46; }
          .pool-card.in-lane:hover, .pool-card.linked-highlight { opacity: 1; }
          .card.linked-highlight { border-color: #ffffff; background: rgba(255,255,255,0.16); box-shadow: 0 0 0 1px rgba(255,255,255,0.88), 0 0 22px rgba(255,255,255,0.42); opacity: 1; }
          .arranger:has(.card.linked-highlight) .card:not(.linked-highlight) { opacity: 0.24; }
          .card-top { display: flex; align-items: center; gap: 8px; }
          .card-id { min-width: 0; flex: 1; }
          .card-title { color: var(--cyc-white); font-size: 0.75rem; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
          .card-sub { color: var(--cyc-white-dim); font-size: 0.5625rem; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
          .card-tags { margin-top: 6px; color: var(--cyc-white-dim); font-size: 0.5625rem; text-transform: uppercase; letter-spacing: 0.08em; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
          .chips { display: flex; flex-wrap: wrap; gap: 4px; margin-top: 6px; }
          .chip { font-size: 0.5625rem; padding: 1px 6px; border: 1px solid rgba(232,244,255,0.22); color: var(--cyc-white-dim); letter-spacing: 0.06em; }
          .chip.amber { color: var(--amber); border-color: var(--amber-dim); }
          .chip.violet { color: var(--violet); border-color: rgba(167,139,250,0.4); }

          .play-btn { flex-shrink: 0; width: 22px; height: 22px; border-radius: 50%; border: 1px solid var(--amber-dim); background: transparent; color: var(--amber); font-size: 0.5rem; cursor: pointer; display: flex; align-items: center; justify-content: center; padding-left: 2px; transition: all 200ms; }
          .play-btn:hover { background: var(--amber); color: #04040a; }
          .play-btn.playing { background: var(--amber); color: #04040a; }
          .profile-link { flex-shrink: 0; width: 22px; height: 22px; border-radius: 50%; border: 1px solid transparent; color: var(--cyc-white-dim); display: flex; align-items: center; justify-content: center; text-decoration: none; transition: all 200ms; }
          .profile-link:hover, .profile-link:focus-visible { color: var(--amber); border-color: var(--amber-dim); background: rgba(255,180,94,0.08); outline: none; }
          .remove-btn { flex-shrink: 0; border: none; background: transparent; color: var(--cyc-white-dim); font-size: 0.875rem; cursor: pointer; padding: 0 2px; }
          .remove-btn:hover { color: var(--rose-light); }
          .lane-pos { flex-shrink: 0; color: var(--amber-dim); font-size: 0.625rem; width: 16px; text-align: right; }

          /* lanes */
          .lanes { display: flex; gap: 16px; overflow-x: auto; padding-bottom: 12px; align-items: flex-start; min-height: 300px; scrollbar-width: none; }
          .lanes::-webkit-scrollbar { width: 0; height: 0; display: none; }
          .lane { flex-shrink: 0; width: 300px; border: 1px solid rgba(232,244,255,0.18); background: rgba(4,4,10,0.5); }
          .lane-head { display: flex; justify-content: space-between; align-items: center; gap: 8px; padding: 10px 12px; border-bottom: 1px solid rgba(232,244,255,0.14); background: rgba(232,244,255,0.03); }
          .lane-name { flex: 1; min-width: 0; background: transparent; border: 1px solid transparent; color: var(--cyc-white); font-family: var(--font-mono); font-size: 0.75rem; font-weight: 600; padding: 2px 4px; }
          .lane-name:hover, .lane-name:focus { border-color: rgba(232,244,255,0.25); outline: none; }
          .lane-meta { display: flex; align-items: center; gap: 8px; flex-shrink: 0; }
          .lane-count, .lane-duration { color: var(--cyc-white-dim); font-size: 0.5625rem; }
          .lane-delete { border: none; background: transparent; color: var(--cyc-white-dim); font-size: 1rem; cursor: pointer; line-height: 1; }
          .lane-delete:hover { color: var(--rose-light); }
          .lane-items { min-height: 120px; padding: 8px; display: flex; flex-direction: column; gap: 6px; transition: background 200ms, box-shadow 200ms; }
          .lane-items.drop-target { background: rgba(255,180,94,0.07); box-shadow: inset 0 0 0 1px var(--amber-dim); }
          .lane-items.drop-target-end::after { content: "release to drop here"; display: block; text-align: center; color: var(--amber-dim); font-size: 0.5625rem; text-transform: uppercase; letter-spacing: 0.12em; padding: 8px 0 2px; }
          .drop-indicator { height: 2px; background: var(--amber); margin: -3px 0; pointer-events: none; }
          .lane-card { padding: 6px 8px; }
          .lane-add { flex-shrink: 0; width: 100px; align-self: flex-start; margin-top: 0; padding: 12px 0; background: transparent; border: 1px dashed rgba(232,244,255,0.25); color: var(--cyc-white-dim); font-family: var(--font-mono); font-size: 0.6875rem; cursor: pointer; text-transform: uppercase; letter-spacing: 0.1em; }
          .lane-add:hover { border-color: var(--amber); color: var(--amber); }
          .lanes-empty { flex: 1; text-align: center; padding: 64px 24px; border: 1px dashed rgba(232,244,255,0.18); }
          .lanes-empty-title { font-family: var(--font-display); font-size: 1.25rem; letter-spacing: 0.12em; text-transform: uppercase; color: var(--cyc-white-dim); margin-bottom: 12px; }
          .lanes-empty .hint { color: var(--cyc-white-dim); max-width: 420px; margin: 0 auto 20px; font-size: 0.6875rem; }

          /* transport */
          .transport { position: fixed; left: 0; right: 0; bottom: 0; display: flex; align-items: center; gap: 12px; padding: 10px 20px 12px; background: rgba(4,4,10,0.92); border-top: 1px solid var(--amber-dim); backdrop-filter: blur(8px); z-index: 50; }
          .transport[hidden] { display: none; }
          .transport-toggle { flex-shrink: 0; width: 30px; height: 30px; border-radius: 50%; border: 1px solid var(--amber); background: var(--amber); color: #04040a; font-size: 0.75rem; cursor: pointer; }
          .transport-info { flex: 1; min-width: 0; }
          .transport-title { color: var(--cyc-white); font-size: 0.75rem; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
          .seek-block { margin-top: 4px; }
          .seek-wrap { position: relative; height: 34px; overflow: hidden; border: 1px solid rgba(232,244,255,0.16); background: linear-gradient(180deg, rgba(16,26,60,0.42), rgba(4,4,10,0.55)); }
          .seek-wrap:focus-within { border-color: var(--amber); box-shadow: 0 0 0 1px rgba(255,180,94,0.24); }
          .seek-waveform { position: absolute; inset: 0; width: 100%; height: 100%; object-fit: fill; opacity: 0.78; mix-blend-mode: screen; pointer-events: none; }
          .seek-fill { position: absolute; left: 0; top: 0; bottom: 0; width: 0%; background: linear-gradient(90deg, rgba(42,58,111,0.12), rgba(255,180,94,0.18)); pointer-events: none; }
          .seek-playhead { position: absolute; top: 0; bottom: 0; left: 0%; width: 2px; margin-left: -1px; background: var(--amber); box-shadow: 0 0 8px rgba(255,180,94,0.85); pointer-events: none; }
          .seek-input { position: absolute; inset: 0; width: 100%; height: 100%; margin: 0; opacity: 0; cursor: pointer; }
          .timecode-row { display: flex; justify-content: space-between; margin-top: 2px; color: var(--cyc-white-dim); font-size: 0.5625rem; font-variant-numeric: tabular-nums; }
          .transport-hint { margin-top: 2px; color: var(--cyc-white-dim); font-size: 0.5625rem; text-transform: uppercase; letter-spacing: 0.1em; }
          .transport-close { align-self: flex-start; border: none; background: transparent; color: var(--cyc-white-dim); font-size: 1.25rem; cursor: pointer; }
          .transport-close:hover { color: var(--rose-light); }

          /* gender stripes */
          .card { border-left-width: 3px; }
          .g-female { border-left-color: var(--rose-light) !important; }
          .g-male { border-left-color: #7dd3fc !important; }
          .g-mixed { border-left-color: var(--violet) !important; }

          /* assignment badge */
          .assigned-badge { margin-top: 4px; font-size: 0.5625rem; color: var(--amber-dim); text-transform: uppercase; letter-spacing: 0.08em; }

          /* exclusivity toggle + legend */
          .excl-toggle { display: flex; align-items: center; gap: 5px; color: var(--cyc-white-dim); font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.1em; cursor: pointer; }
          .excl-toggle input { accent-color: var(--amber); }
          .color-legend { margin-left: auto; color: rgba(232,244,255,0.3); font-size: 0.5625rem; cursor: help; }

          @media (max-width: 900px) {
            .stage { grid-template-columns: 1fr; }
            .pool { position: static; max-height: 320px; }
          }
        CSS
      end
    end
  end
end
