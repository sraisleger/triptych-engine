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
      def initialize(lanes:, token:)
        @lanes = lanes
        @token = token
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
                data_radio_player_payload_value: payload_json) do
              audio(data_radio_player_target: "audio", preload: "metadata")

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

              # ---------- program log ----------
              div(class: "logbook") do
                div(class: "log-head") { "— Tonight's Program Log —" }
                ul(class: "log-list", data_radio_player_target: "log")
              end

              div(class: "backlink") do
                a(href: "/trip/playlists") { "◂ arranger" }
              end
            end
          end
        end
      end

      private

      def payload_json
        data = @lanes.map do |lane|
          {
            id: lane.id,
            name: lane.name,
            items: lane.items.map do |item|
              {
                id: item.id,
                title: item.snapshot["title"],
                url: item.stream_url,
                duration: item.snapshot["duration"],
                bpm: item.snapshot["bpm"],
                key: item.snapshot["key"],
                genres: item.snapshot["genres"]
              }
            end
          }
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

          .backlink a { color: rgba(232,244,255,0.35); font-size: 11px; text-decoration: none; letter-spacing: 0.1em; }
          .backlink a:hover { color: rgba(232,244,255,0.7); }
        CSS
      end
    end
  end
end
