# frozen_string_literal: true

module Triptych
  module Views
    # RadioPlayer — "Tombstone" cathedral-radio port from the multiplex TS
    # prototype, rebuilt as a triptych Phlex component. The antique material
    # palette (walnut/brass/cream/Cinzel) is intrinsic to the extraction;
    # the page frame uses Night Cyclorama tokens.
    #
    # Mapping onto the playlist domain:
    #   band selector  = parallel playlist lanes (AM/FM/SW metaphor)
    #   stations       = lane items (tracks), FM frequency derived from index
    #   program log    = clickable tracklist
    #   renditions     = profiler variants — DEFERRED to feedback spec v2
    #   feedback keys  = DEFERRED to listener-feedback spec (see docs)
    class RadioPlayer < Triptych::ApplicationComponent
      def initialize(lanes:, token:, schedules: {}, visuals: false)
        @lanes = lanes
        @token = token
        @schedules = schedules
        @visuals = visuals
      end

      def view_template
        doctype
        html(lang: "en") do
          head do
            title { "Triptych Wireless" }
            meta(charset: "utf-8")
            meta(name: "viewport", content: "width=device-width, initial-scale=1")
            link(rel: "preconnect", href: "https://fonts.googleapis.com")
            link(rel: "stylesheet", href: "https://fonts.googleapis.com/css2?family=Cinzel:wght@400;600;700&family=IBM+Plex+Mono:wght@400;500&display=swap")
            javascript_importmap_tags
            style { plain(css) }
          end
          body do
            div(class: "radio-page", data_controller: "radio-player",
                data_radio_player_payload_value: payload_json,
                data_radio_player_token_value: @token,
                data_radio_player_static_url_value: "/trip/radio/tuning_static",
                data_radio_player_affects_value: affects_json) do
              audio(data_radio_player_target: "audio deckA", preload: "metadata")
              audio(data_radio_player_target: "deckB", preload: "metadata")

              div(class: "radio-deck") do
              # ---------- cabinet ----------
              div(class: "cabinet") do
                div(class: "nameplate") { "Triptych Wireless" }

                # backlit dial
                div(class: "dial-wrap") do
                  div(class: "dial", data_radio_player_target: "dial") do
                    div(class: "dial-glass")
                    div(class: "dial-static", data_radio_player_target: "static", style: "display:none")
                    div(class: "dial-inner") do
                      div(class: "dial-caption") { "Frequency Modulation" }
                      div(class: "dial-freq") do
                        span(data_radio_player_target: "freq") { "—.—" }
                        span(class: "mhz") { "MHz" }
                      end
                      div(class: "dial-title", data_radio_player_target: "title") { "select a band" }
                      div(class: "dial-sub") do
                        span(data_radio_player_target: "lane") { "—" }
                        plain " · "
                        span(data_radio_player_target: "clock") { "0:00 / 0:00" }
                      end
                      # dial scale
                      div(class: "scale") do
                        div(class: "ticks") do
                          21.times do |i|
                            div(class: i % 5 == 0 ? "tick major" : "tick")
                          end
                        end
                        div(class: "scale-labels") do
                          %w[88 92 96 100 104 108].each { |n| span { n } }
                        end
                        div(class: "needle", data_radio_player_target: "needle")
                      end
                      # seek hairline
                      button(type: "button", class: "hairline", aria_label: "Seek",
                             data_action: "click->radio-player#seek") do
                        span(class: "hairline-track")
                        span(class: "hairline-fill", data_radio_player_target: "progress")
                      end
                    end
                  end
                end

                # band selector (lanes)
                div(class: "band-caption") { "— Bands —" }
                div(class: "bands", data_radio_player_target: "bands")

                # transport
                div(class: "transport") do
                  button(type: "button", class: "tbtn", title: "Previous station",
                         data_action: "radio-player#prev") { "◂◂" }
                  button(type: "button", class: "tbtn wide", title: "Play / pause",
                         data_radio_player_target: "playBtn", data_action: "radio-player#toggle") { "▶" }
                  button(type: "button", class: "tbtn", title: "Next station",
                         data_action: "radio-player#next") { "▸▸" }
                end

                # feedback keys — Reject / Keep / Beloved + affect tags
                div(class: "fb-caption") { "— Listener's Keys —" }
                div(class: "fb-row") do
                  button(type: "button", class: "fb-key fb-reject", title: "Reject",
                         data_radio_player_target: "rejectBtn",
                         data_action: "radio-player#rateDown") { "Reject" }
                  button(type: "button", class: "fb-key fb-keep", title: "Keep",
                         data_radio_player_target: "keepBtn",
                         data_action: "radio-player#rateUp") { "Keep" }
                  button(type: "button", class: "fb-key fb-beloved", title: "Beloved",
                         data_radio_player_target: "belovedBtn",
                         data_action: "radio-player#rateFav") { "Beloved" }
                  button(type: "button", class: "fb-key fb-affect-toggle", title: "How it hits you",
                         data_radio_player_target: "affectToggle",
                         data_action: "radio-player#toggleAffectPanel") { "Feeling" }
                end
                div(class: "fb-affect-panel", style: "display:none",
                    data_radio_player_target: "affectPanel")
                div(class: "fb-state", data_radio_player_target: "fbState") { " " }

                # volume
                div(class: "vol-row") do
                  button(type: "button", class: "mute", data_radio_player_target: "muteBtn",
                         data_action: "radio-player#mute") { "Volume" }
                  input(type: "range", min: 0, max: 100, value: 80, class: "vol",
                        data_radio_player_target: "volume", data_action: "input->radio-player#setVolume")
                end

                # speaker grille
                div(class: "grille-wrap") do
                  div(class: "grille") do
                    div(class: "grille-glow", data_radio_player_target: "grilleGlow")
                  end
                end
              end

              # ---------- storyboard stage (SB-602, behind ?visuals=1) ----------
              if @visuals
                div(class: "sb-stage", data_controller: "triptych--storyboard-stage",
                    data_triptych__storyboard_stage_frames_url_value: "/trip/storyboard/{realm}/frames.json") do
                  div(class: "sb-viewport", data_triptych__storyboard_stage_target: "viewport") do
                    div(class: "sb-layer a", data_triptych__storyboard_stage_target: "layerA")
                    div(class: "sb-layer b", data_triptych__storyboard_stage_target: "layerB")
                    div(class: "sb-intertitle", data_triptych__storyboard_stage_target: "intertitle", style: "display:none")
                  end
                  div(class: "sb-realmrow") do
                    span(class: "sb-caption") { "— Elsewhere Lens —" }
                    Triptych::Storyboard::Board::REALMS.each do |r|
                      button(type: "button", class: "sb-realm", data: { realm: r, "triptych--storyboard-stage-target": "realmBtn", action: "triptych--storyboard-stage#switchRealm" }) { r == "meantime" ? "M" : (r == "blind_love_atheist" ? "B" : "E") }
                    end
                  end
                end
              end

              # ---------- program log ----------
              div(class: "logbook") do
                div(class: "log-head") { "— Tonight's Program Log —" }
                ul(class: "log-list", data_radio_player_target: "log")
              end

              end

              div(class: "backlink") do
                a(href: "/trip/playlists") { "◂ arranger" }
                a(href: "/trip/tarot") { "tarot" }
                a(href: "/trip/almanac") { "almanac" }
                a(href: "/trip/hexagram") { "hexagram" }
              end
            end
          end
        end
      end

      private

      def payload_json
        boards_by_lane = Triptych::Storyboard::Board.active.group_by(&:parent_id)
        data = @lanes.map do |lane|
          {
            id: lane.id,
            name: lane.name,
            realm: boards_by_lane[lane.id]&.first&.realm,
            items: slots_for(lane)
          }
        end
        ERB::Util.json_escape(data.to_json)
      end

      # The broadcast schedule (items + approved breaks) when available;
      # bare items otherwise. Breaks carry kind="break" + break_kind so the
      # player can render and skip feedback keys for them.
      def slots_for(lane)
        schedule = @schedules[lane.id]
        slots = schedule.presence || Triptych::Radio::Schedule.for(lane)
        slots.map do |slot|
          {
            id: slot[:id],
            title: slot[:title],
            url: slot[:stream_url],
            duration: slot[:duration_sec] || slot[:duration],
            bpm: slot[:bpm],
            key: slot[:key],
            genres: slot[:genres],
            energy: slot[:energy],
            moods: slot[:moods],
            score: slot[:score],
            reason: slot[:reason],
            kind: slot[:kind],
            break_kind: slot[:break_kind],
            song_key: slot[:song_key]
          }
        end
      end

      def affects_json
        data = Triptych::Feedback::Rating::AFFECTS.map do |key, pres|
          { key: key, emoji: pres[:emoji], label: pres[:label] }
        end
        ERB::Util.json_escape(data.to_json)
      end

      def css
        <<~CSS
          * { box-sizing: border-box; margin: 0; padding: 0; }
          body {
            background: #060a14;
            background-image: radial-gradient(ellipse 80% 60% at 50% 0%, rgba(30,50,90,0.25), transparent 70%);
            min-height: 100vh; font-family: 'IBM Plex Mono', monospace;
            display: flex; justify-content: center;
          }
          .radio-page { width: 100%; max-width: 480px; padding: 28px 14px 60px; display: flex; flex-direction: column; align-items: center; gap: 22px; }
          .radio-deck { display: flex; flex-direction: column; align-items: center; gap: 22px; width: 100%; }
          @media (min-width: 1240px) {
            .radio-page { max-width: 1400px; }
            .radio-deck { flex-direction: row; align-items: flex-start; justify-content: center; gap: 28px; }
            .radio-deck .cabinet { flex: 0 0 460px; margin-top: 0; }
            .radio-deck .sb-stage { flex: 0 0 360px; margin-top: 0; }
            .radio-deck .logbook { flex: 0 0 400px; margin-top: 0; max-height: none; }
            .radio-deck .log-list { max-height: 640px; }
          }

          /* ---------- cathedral cabinet ---------- */
          .cabinet {
            width: 100%; max-width: 460px; position: relative;
            border: 3px solid #17100a;
            border-radius: 999px 999px 20px 20px / 210px 210px 20px 20px;
            background:
              repeating-linear-gradient(90deg, rgba(0,0,0,0.14) 0 2px, rgba(255,220,170,0.03) 2px 5px, rgba(0,0,0,0.10) 5px 9px),
              linear-gradient(160deg, #4a2c15 0%, #36200f 34%, #241305 70%, #170b03 100%);
            box-shadow: 0 30px 70px rgba(0,0,0,0.75), inset 0 2px 0 rgba(255,220,170,0.12), inset 0 -8px 22px rgba(0,0,0,0.55);
            padding-bottom: 4px;
          }
          .nameplate {
            margin: 64px auto 4px; width: fit-content;
            padding: 4px 16px; border: 1px solid #8f6f31; border-radius: 2px;
            font-family: 'Cinzel', serif; font-size: 10px; letter-spacing: 0.34em; text-transform: uppercase;
            color: #c9a24b;
            background: linear-gradient(180deg, rgba(20,12,5,0.7), rgba(34,20,8,0.7));
            box-shadow: inset 0 1px 2px rgba(0,0,0,0.8), 0 1px 0 rgba(255,220,170,0.10);
          }

          /* ---------- backlit dial ---------- */
          .dial-wrap { padding: 8px 20px 0; }
          .dial {
            position: relative; overflow: hidden;
            border: 2px solid #0d0804;
            border-radius: 140px 140px 12px 12px / 60px 60px 12px 12px;
            background: linear-gradient(180deg, #f7ecd0 0%, #efdfae 55%, #e0c892 100%);
            box-shadow: inset 0 0 34px rgba(255,190,80,0.5), inset 0 2px 8px rgba(120,70,10,0.35), 0 2px 6px rgba(0,0,0,0.6);
          }
          .dial.tuning { background: linear-gradient(180deg, #efe0b8 0%, #e8d5a4 55%, #d9c28c 100%); }
          .dial-glass {
            position: absolute; inset: 0; pointer-events: none;
            background: radial-gradient(ellipse 90% 46% at 50% -6%, rgba(255,255,255,0.35), rgba(255,255,255,0) 70%);
          }
          .dial-static {
            position: absolute; inset: 0; pointer-events: none;
            background: repeating-linear-gradient(0deg, rgba(90,60,20,0.14) 0 1px, transparent 1px 3px);
            animation: flicker 0.18s infinite;
          }
          @keyframes flicker { 50% { opacity: 0.4; } }
          .dial-inner { position: relative; padding: 16px 20px 12px; text-align: center; }
          .dial-caption { font-family: 'Cinzel', serif; font-size: 10px; letter-spacing: 0.3em; text-transform: uppercase; color: #7a5a22; }
          .dial-freq { font-family: 'IBM Plex Mono', monospace; font-weight: 700; font-size: 2.6rem; line-height: 1; margin-top: 4px; color: #3a2a10; text-shadow: 0 1px 0 rgba(255,255,255,0.4); font-variant-numeric: tabular-nums; }
          .dial-freq .mhz { font-size: 1rem; vertical-align: top; margin-left: 4px; color: #7a5a22; }
          .dial-title { margin-top: 4px; font-family: 'Cinzel', serif; font-size: 0.875rem; font-weight: 600; letter-spacing: 0.02em; color: #4a3410; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
          .dial-sub { font-size: 11px; font-style: italic; color: #7a5a22; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }

          .scale { position: relative; margin-top: 12px; height: 32px; }
          .ticks { position: absolute; inset: 4px 4px auto; display: flex; justify-content: space-between; }
          .tick { width: 1px; height: 8px; background: #8a6c34; }
          .tick.major { height: 14px; background: #5a4018; }
          .scale-labels { position: absolute; inset: 18px 4px auto; display: flex; justify-content: space-between; font-size: 8px; color: #7a5a22; }
          .needle {
            position: absolute; top: 0; bottom: 4px; width: 2px; left: 50%;
            background: #a02818; box-shadow: 0 0 5px rgba(160,40,24,0.8);
            transition: left 0.7s ease;
          }

          .hairline { position: relative; display: block; width: 100%; height: 12px; margin-top: 4px; cursor: pointer; background: none; border: none; }
          .hairline-track { position: absolute; left: 0; right: 0; top: 4px; height: 3px; border-radius: 2px; background: #b89a5e; }
          .hairline-fill { position: absolute; left: 0; top: 4px; height: 3px; border-radius: 2px; background: #7a3a14; width: 0%; }

          /* ---------- bands / transport ---------- */
          .band-caption, .log-head {
            font-family: 'Cinzel', serif; text-align: center; font-size: 9px;
            letter-spacing: 0.3em; text-transform: uppercase; color: #8f6f31;
            padding: 14px 0 8px;
          }
          .bands { display: flex; justify-content: center; gap: 8px; flex-wrap: wrap; padding: 0 20px; }
          .band {
            min-width: 44px; height: 36px; padding: 0 10px;
            border-radius: 8px; border: 1px solid #4a3a28; cursor: pointer;
            font-family: 'IBM Plex Mono', monospace; font-size: 11px; color: #b8a37c;
            background: linear-gradient(180deg, #33241a, #150d06);
            box-shadow: 0 3px 0 #0a0603, inset 0 1px 0 rgba(255,225,170,0.12);
            transition: all 0.15s;
          }
          .band:active { transform: translateY(2px); }
          .band.active {
            color: #ffe9b0; border-color: #c9a24b;
            background: linear-gradient(180deg, #5a3a1c, #33200e);
            box-shadow: inset 0 2px 6px rgba(0,0,0,0.7), 0 0 12px rgba(242,190,90,0.4);
            transform: translateY(2px);
          }

          .transport { display: flex; justify-content: center; gap: 12px; padding: 14px 20px 0; }
          .tbtn {
            height: 40px; width: 48px; border-radius: 8px; border: 1px solid #4a3a28;
            cursor: pointer; font-family: 'IBM Plex Mono', monospace; font-size: 14px; color: #e8d5a8;
            background: linear-gradient(180deg, #3a2a18 0%, #241708 60%, #150d05 100%);
            box-shadow: 0 3px 0 #0a0603, 0 5px 8px rgba(0,0,0,0.5), inset 0 1px 0 rgba(255,225,170,0.16);
            transition: all 0.1s;
          }
          .tbtn.wide { width: 72px; }
          .tbtn:active { transform: translateY(2px); }

          /* ---------- listener's keys (feedback) ---------- */
          .fb-caption {
            font-family: 'Cinzel', serif; text-align: center; font-size: 9px;
            letter-spacing: 0.3em; text-transform: uppercase; color: #8f6f31;
            padding: 12px 0 4px;
          }
          .fb-row { display: flex; justify-content: center; gap: 10px; padding: 4px 20px 0; }
          .fb-key {
            height: 38px; min-width: 64px; padding: 0 12px; border-radius: 19px;
            cursor: pointer; font-family: 'Cinzel', serif; font-size: 10px;
            letter-spacing: 0.12em; text-transform: uppercase;
            border: 1px solid #2a1a0c; color: #d8c090;
            background:
              radial-gradient(ellipse 90% 60% at 50% 0%, rgba(255,220,170,0.14), transparent 60%),
              linear-gradient(180deg, #3a2314 0%, #241207 55%, #120a04 100%);
            box-shadow: 0 3px 0 #0a0603, 0 5px 8px rgba(0,0,0,0.5), inset 0 1px 0 rgba(255,225,170,0.18), inset 0 -3px 6px rgba(0,0,0,0.5);
            transition: all 0.12s;
          }
          .fb-key:active { transform: translateY(2px); box-shadow: 0 1px 0 #0a0603, inset 0 2px 6px rgba(0,0,0,0.7); }
          .fb-key.active {
            color: #ffe9b0; border-color: #c9a24b;
            background:
              radial-gradient(ellipse 90% 60% at 50% 0%, rgba(255,220,150,0.28), transparent 60%),
              linear-gradient(180deg, #5a3a1c, #33200e);
            box-shadow: inset 0 2px 6px rgba(0,0,0,0.7), 0 0 14px rgba(242,190,90,0.45);
            transform: translateY(2px);
          }
          .fb-reject.active { color: #e8a090; border-color: #a05038; box-shadow: inset 0 2px 6px rgba(0,0,0,0.7), 0 0 14px rgba(200,80,50,0.4); }
          .fb-beloved.active { color: #ffdca8; border-color: #d8a24b; box-shadow: inset 0 2px 6px rgba(0,0,0,0.7), 0 0 18px rgba(255,190,90,0.6); }
          .fb-affect-panel {
            display: flex; flex-wrap: wrap; justify-content: center; gap: 6px;
            padding: 10px 30px 0;
          }
          .fb-affect-chip {
            display: flex; align-items: center; gap: 4px;
            padding: 4px 8px; border-radius: 12px; cursor: pointer;
            font-family: 'IBM Plex Mono', monospace; font-size: 10px; color: #b8a37c;
            border: 1px solid #4a3a28;
            background: linear-gradient(180deg, #2a1c10, #150d06);
            box-shadow: inset 0 1px 0 rgba(255,225,170,0.10);
          }
          .fb-affect-chip.active {
            color: #ffe9b0; border-color: #c9a24b;
            background: linear-gradient(180deg, #4a3018, #241708);
            box-shadow: inset 0 2px 4px rgba(0,0,0,0.6), 0 0 8px rgba(242,190,90,0.3);
          }
          .fb-state {
            text-align: center; font-family: 'IBM Plex Mono', monospace; font-size: 9px;
            color: #8f6f31; padding: 6px 20px 0; min-height: 14px; font-style: italic;
          }

          /* ---------- volume ---------- */
          .vol-row { display: flex; align-items: center; gap: 12px; padding: 12px 24px 8px; }
          .mute {
            font-family: 'Cinzel', serif; font-size: 10px; letter-spacing: 0.2em; text-transform: uppercase;
            color: #8f6f31; background: none; border: none; cursor: pointer; flex-shrink: 0;
          }
          .mute.muted { color: #d06048; }
          .mute:hover { color: #ffe9b0; }
          .vol { flex: 1; height: 6px; border-radius: 999px; appearance: none; cursor: pointer; accent-color: #c9a24b; background: #33241280; }

          /* ---------- speaker grille ---------- */
          .grille-wrap { padding: 8px 20px 24px; }
          .grille {
            height: 80px; border: 2px solid #0d0804; overflow: hidden;
            border-radius: 90px 90px 10px 10px / 40px 40px 10px 10px;
            background: repeating-linear-gradient(90deg, #120a04 0 5px, #3a2410 5px 8px, #56370f 8px 10px, #241505 10px 14px);
            box-shadow: inset 0 6px 16px rgba(0,0,0,0.85), inset 0 -2px 6px rgba(0,0,0,0.6);
          }
          .grille-glow { width: 100%; height: 100%; transition: background 0.6s; }
          .grille-glow.on { background: radial-gradient(ellipse 60% 80% at 50% 60%, rgba(255,180,80,0.10), transparent 70%); }

          /* ---------- storyboard stage ---------- */
          .sb-stage { width: 100%; max-width: 460px; margin-top: 16px; flex-shrink: 0; }
          .sb-viewport { position: relative; width: 100%; aspect-ratio: 9/16; max-height: 520px; overflow: hidden; border: 2px solid #0d0804; border-radius: 6px; background: linear-gradient(180deg, #241705, #120a04); }
          .sb-layer { position: absolute; inset: 0; background-size: cover; background-position: center; opacity: 0; transition: opacity 0.9s ease; display: flex; align-items: center; justify-content: center; }
          .sb-layer.visible { opacity: 1; }
          .sb-layer.keyart { background-size: cover; opacity: 1; }
          .sb-intertitle { position: absolute; left: 0; right: 0; bottom: 8%; text-align: center; font-family: 'Cinzel', serif; font-size: 1rem; color: #f4e8d1; text-shadow: 0 1px 3px #000, 0 0 12px rgba(0,0,0,0.9); padding: 0 20px; pointer-events: none; }
          .sb-realmrow { display: flex; align-items: center; justify-content: center; gap: 8px; padding: 8px 0 0; }
          .sb-caption { font-family: 'Cinzel', serif; font-size: 9px; letter-spacing: 0.3em; text-transform: uppercase; color: #8f6f31; margin-right: 6px; }
          .sb-realm { width: 30px; height: 30px; border-radius: 50%; border: 1px solid #4a3a28; cursor: pointer; font-family: 'Cinzel', serif; font-size: 11px; color: #b8a37c; background: linear-gradient(180deg, #33241a, #150d06); }
          .sb-realm.active { color: #ffe9b0; border-color: #c9a24b; box-shadow: 0 0 10px rgba(242,190,90,0.4); }
          @media (prefers-reduced-motion: reduce) { .sb-layer { transition: none; } }

          /* ---------- program log ---------- */
          .logbook {
            width: 100%; max-width: 460px; border: 1px solid #8a7040; border-radius: 2px; overflow: hidden;
            background: linear-gradient(180deg, #efe3c2 0%, #e7d5a9 100%);
            box-shadow: 0 14px 34px rgba(0,0,0,0.6), inset 0 0 40px rgba(150,110,50,0.15);
          }
          .log-head { color: #6a4c18; border-bottom: 1px solid #b89a5e; padding: 8px 16px; font-size: 11px; }
          .log-list { max-height: 340px; overflow-y: auto; list-style: none; }
          .log-list button {
            width: 100%; text-align: left; padding: 8px 16px; display: flex; align-items: center; gap: 12px;
            cursor: pointer; background: none; border: none; border-left: 3px solid transparent;
            transition: background 0.15s;
          }
          .log-list button:hover { background: rgba(160,110,40,0.10); }
          .log-list button.current { background: rgba(160,110,40,0.18); border-left-color: #7a3a14; }
          .log-freq { font-family: 'IBM Plex Mono', monospace; font-size: 10px; width: 40px; flex-shrink: 0; color: #8a6c34; font-variant-numeric: tabular-nums; }
          .log-title { flex: 1; font-family: 'Cinzel', serif; font-size: 0.875rem; color: #3a2a10; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
          .log-meta { font-family: 'IBM Plex Mono', monospace; font-size: 9px; color: #8a6c34; flex-shrink: 0; }
          .log-empty { padding: 18px; text-align: center; font-family: 'Cinzel', serif; font-size: 12px; color: #a08a5c; font-style: italic; }

          .backlink { display: flex; gap: 16px; justify-content: center; }
          .backlink a { color: rgba(232,244,255,0.35); font-size: 11px; text-decoration: none; letter-spacing: 0.1em; }
          .backlink a:hover { color: rgba(232,244,255,0.7); }
        CSS
      end
    end
  end
end
