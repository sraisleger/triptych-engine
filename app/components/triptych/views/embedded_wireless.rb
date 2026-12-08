# frozen_string_literal: true

# DIRECTION CONTRACT — Embedded Wireless
# THESIS: the receiver is a booth instrument, not furniture. One horizontal
# strip of hairlines and mono readouts hung above the running order — the
# lighting booth's monitor radio. Refuses the tombstone cabinet entirely:
# no walnut, no arch, no grille cloth.
# OWN-WORLD: Night Cyclorama — cobalt glass readouts, hairline rules, stencil
# micro-labels, amber only for what is live: the needle, the on-air lamp, the
# playing row, the active band.
# STORY: generate a playlist, then hear it without leaving the surface. Two
# bands only — the fresh lane and the favorites lane; the listener's keys
# ride along because ratings shape the next generation.
module Triptych
  module Views
    # Shared embedded receiver for the divination players (tarot / almanac /
    # hexagram). Reuses the host radio-player Stimulus brain with a cyclorama
    # skin: every target the controller requires is present, compacted into
    # one instrument strip. Bands = the freshly generated lane plus the
    # listener's favorites lane — nothing else, no station selector.
    class EmbeddedWireless < Triptych::ApplicationComponent
      def initialize(lane:, token:, generated_label: "the reading")
        @lane = lane
        @token = token
        @generated_label = generated_label
      end

      def view_template
        div(class: "wl", data_controller: "radio-player",
            data_radio_player_payload_value: payload_json,
            data_radio_player_token_value: @token,
            data_radio_player_static_url_value: "/trip/radio/tuning_static",
            data_radio_player_affects_value: affects_json,
            data_radio_player_autoselect_value: "true",
            data_radio_player_log_style_value: "rich") do
          audio(data_radio_player_target: "audio deckA", preload: "metadata")
          audio(data_radio_player_target: "deckB", preload: "metadata")

          # ---------- readout strip (the dial, compressed) ----------
          div(class: "wl-dial", data_radio_player_target: "dial") do
            div(class: "wl-static", data_radio_player_target: "static", style: "display:none")
            div(class: "wl-readout") do
              div(class: "wl-freq") do
                span(data_radio_player_target: "freq") { "—.—" }
                span(class: "wl-mhz") { "MHz" }
              end
              div(class: "wl-now") do
                div(class: "wl-title", data_radio_player_target: "title") { "arm a band" }
                div(class: "wl-sub") do
                  span(data_radio_player_target: "lane") { "—" }
                  plain " · "
                  span(data_radio_player_target: "clock") { "0:00 / 0:00" }
                end
              end
              div(class: "wl-lamp-wrap") do
                span(class: "wl-lamp-label") { "on air" }
                span(class: "wl-lamp", data_radio_player_target: "grilleGlow")
              end
            end
            div(class: "wl-ruler") do
              div(class: "wl-ticks") do
                21.times { |i| span(class: i % 5 == 0 ? "wl-tick major" : "wl-tick") }
              end
              div(class: "wl-needle", data_radio_player_target: "needle")
            end
            button(type: "button", class: "wl-hairline", aria_label: "Seek",
                   data_action: "click->radio-player#seek") do
              span(class: "wl-hairline-track")
              span(class: "wl-hairline-fill", data_radio_player_target: "progress")
            end
          end

          # ---------- transport + bands + volume ----------
          div(class: "wl-deck-row") do
            div(class: "wl-transport") do
              button(type: "button", class: "wl-key", title: "Previous station",
                     data_action: "radio-player#prev") { "◂◂" }
              button(type: "button", class: "wl-key wide", title: "Play / pause",
                     data_radio_player_target: "playBtn", data_action: "radio-player#toggle") { "▶" }
              button(type: "button", class: "wl-key", title: "Next station",
                     data_action: "radio-player#next") { "▸▸" }
            end
            div(class: "wl-bands", data_radio_player_target: "bands")
            div(class: "wl-vol") do
              button(type: "button", class: "wl-mute", data_radio_player_target: "muteBtn",
                     data_action: "radio-player#mute") { "vol" }
              input(type: "range", min: 0, max: 100, value: 80, class: "wl-vol-range",
                    data_radio_player_target: "volume", data_action: "input->radio-player#setVolume")
            end
          end

          # ---------- listener's keys ----------
          div(class: "wl-fb") do
            button(type: "button", class: "wl-fb-key wl-reject", title: "Reject",
                   data_radio_player_target: "rejectBtn",
                   data_action: "radio-player#rateDown") { "Reject" }
            button(type: "button", class: "wl-fb-key wl-keep", title: "Keep",
                   data_radio_player_target: "keepBtn",
                   data_action: "radio-player#rateUp") { "Keep" }
            button(type: "button", class: "wl-fb-key wl-beloved", title: "Beloved",
                   data_radio_player_target: "belovedBtn",
                   data_action: "radio-player#rateFav") { "Beloved" }
            button(type: "button", class: "wl-fb-key wl-feeling", title: "How it hits you",
                   data_radio_player_target: "affectToggle",
                   data_action: "radio-player#toggleAffectPanel") { "Feeling" }
            span(class: "wl-fb-state", data_radio_player_target: "fbState") { " " }
          end
          div(class: "wl-affect-panel", style: "display:none",
              data_radio_player_target: "affectPanel")

          # ---------- program log (click to tune) ----------
          ul(class: "wl-log", data_radio_player_target: "log")

          style { raw(Phlex::SGML::SafeValue.new(css)) }
        end
      end

      private

      def lanes
        @lanes ||= begin
          list = []
          list << { lane: @lane, short: @generated_label } if @lane
          favorites = favorites_lane
          list << { lane: favorites, short: "favorites" } if favorites
          list
        end
      end

      def favorites_lane
        lane = Triptych::Feedback::Favorites.lane
        lane if lane && lane.items.any?
      rescue StandardError
        nil
      end

      def payload_json
        data = lanes.map do |entry|
          lane = entry[:lane]
          {
            id: lane.id,
            name: lane.name,
            short: entry[:short],
            items: slots_for(lane)
          }
        end
        ERB::Util.json_escape(data.to_json)
      end

      def slots_for(lane)
        Triptych::Radio::Schedule.for(lane).map do |slot|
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
          .wl { margin: 34px 0 8px; border-top: 1px solid rgba(232,244,255,.22); padding-top: 0; }
          .wl audio { display: none; }

          /* ---------- readout strip ---------- */
          .wl-dial { position: relative; padding: 18px 0 10px; transition: background 1.2s var(--ease, ease); }
          .wl-dial.tuning { background: linear-gradient(180deg, rgba(255,180,94,.05), transparent 70%); }
          .wl-static { position: absolute; inset: 0; pointer-events: none; overflow: hidden; }
          .wl-static::after { content: ""; position: absolute; inset: 0; opacity: .5;
            background: repeating-linear-gradient(90deg, rgba(255,180,94,.06) 0 1px, transparent 1px 3px); }
          .wl-readout { display: flex; align-items: baseline; gap: 18px; flex-wrap: wrap; }
          .wl-freq { font-size: 1.5rem; font-weight: 700; letter-spacing: .04em; color: var(--cyc-white, #e8f4ff); white-space: nowrap; }
          .wl-mhz { font-size: .6rem; font-weight: 400; letter-spacing: .2em; text-transform: uppercase; color: var(--faint, rgba(232,244,255,.56)); margin-left: 6px; }
          .wl-now { flex: 1; min-width: 200px; }
          .wl-title { font-family: var(--stencil, serif); font-size: 1.05rem; letter-spacing: .1em; text-transform: uppercase; color: var(--cyc-white, #e8f4ff);
            white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
          .wl-sub { font-size: .68rem; color: var(--soft, rgba(232,244,255,.74)); margin-top: 3px; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
          .wl-lamp-wrap { display: flex; align-items: center; gap: 7px; }
          .wl-lamp-label { font-size: .56rem; letter-spacing: .18em; text-transform: uppercase; color: var(--faint, rgba(232,244,255,.56)); }
          .wl-lamp { width: 8px; height: 8px; border-radius: 50%; background: rgba(232,244,255,.14); transition: background .5s ease, box-shadow .5s ease; }
          .wl-lamp.on { background: var(--amber, #ffb45e); box-shadow: 0 0 10px rgba(255,180,94,.75); }

          /* ---------- ruler + needle ---------- */
          .wl-ruler { position: relative; margin-top: 14px; height: 14px; }
          .wl-ticks { display: flex; justify-content: space-between; align-items: flex-end; height: 100%; }
          .wl-tick { width: 1px; height: 5px; background: rgba(232,244,255,.22); }
          .wl-tick.major { height: 9px; background: rgba(232,244,255,.4); }
          .wl-needle { position: absolute; top: -3px; bottom: -3px; width: 2px; left: 6%;
            background: var(--amber, #ffb45e); box-shadow: 0 0 8px rgba(255,180,94,.6);
            transition: left 1.2s var(--ease, ease); }

          /* ---------- seek hairline ---------- */
          .wl-hairline { display: block; width: 100%; padding: 8px 0; margin-top: 2px; background: none; border: 0; cursor: pointer; }
          .wl-hairline-track { display: block; height: 1px; background: rgba(232,244,255,.18); position: relative; }
          .wl-hairline-fill { position: absolute; left: 0; top: -0.5px; height: 2px; width: 0; background: var(--rose, #e08aa5); }

          /* ---------- transport / bands / volume ---------- */
          .wl-deck-row { display: flex; align-items: center; gap: 20px; flex-wrap: wrap; margin-top: 10px; }
          .wl-transport { display: flex; gap: 6px; }
          .wl-key { min-width: 40px; min-height: 34px; padding: 0 10px; background: none; border: 1px solid rgba(232,244,255,.25); border-radius: 3px;
            color: var(--soft, rgba(232,244,255,.74)); font-family: inherit; font-size: .8rem; cursor: pointer; transition: border-color .2s, color .2s; }
          .wl-key:hover { border-color: var(--amber, #ffb45e); color: var(--amber, #ffb45e); }
          .wl-key.wide { min-width: 52px; }
          .wl-bands { display: flex; gap: 6px; flex-wrap: wrap; }
          .wl-bands .band { min-height: 34px; padding: 0 14px; background: none; border: 1px solid rgba(232,244,255,.25); border-radius: 3px;
            color: var(--faint, rgba(232,244,255,.56)); font-family: inherit; font-size: .62rem; letter-spacing: .14em; text-transform: uppercase;
            cursor: pointer; transition: border-color .2s, color .2s; }
          .wl-bands .band:hover { border-color: var(--rose, #e08aa5); color: var(--rose, #e08aa5); }
          .wl-bands .band.active { border-color: var(--amber, #ffb45e); color: var(--amber, #ffb45e); }
          .wl-vol { display: flex; align-items: center; gap: 8px; margin-left: auto; }
          .wl-mute { background: none; border: 0; color: var(--faint, rgba(232,244,255,.56)); font-family: inherit; font-size: .6rem;
            letter-spacing: .16em; text-transform: uppercase; cursor: pointer; padding: 4px; }
          .wl-mute:hover { color: var(--amber, #ffb45e); }
          .wl-vol-range { width: 90px; height: 2px; accent-color: var(--amber, #ffb45e); }

          /* ---------- listener's keys ---------- */
          .wl-fb { display: flex; align-items: center; gap: 6px; flex-wrap: wrap; margin-top: 14px; }
          .wl-fb-key { min-height: 32px; padding: 0 14px; background: none; border: 1px solid rgba(232,244,255,.2); border-radius: 3px;
            color: var(--soft, rgba(232,244,255,.74)); font-family: inherit; font-size: .62rem; letter-spacing: .12em; text-transform: uppercase;
            cursor: pointer; transition: border-color .2s, color .2s; }
          .wl-fb-key:hover { border-color: var(--soft, rgba(232,244,255,.74)); }
          .wl-fb-key.active, .wl-fb-key[aria-pressed="true"] { border-color: var(--amber, #ffb45e); color: var(--amber, #ffb45e); }
          .wl-fb-state { font-size: .62rem; color: var(--rose, #e08aa5); margin-left: 8px; }
          .wl-affect-panel { margin-top: 8px; }
          .wl-affect-panel button { min-height: 30px; padding: 0 10px; margin: 0 4px 4px 0; background: none; border: 1px solid rgba(232,244,255,.18);
            border-radius: 3px; color: var(--soft, rgba(232,244,255,.74)); font-family: inherit; font-size: .66rem; cursor: pointer; }
          .wl-affect-panel button:hover { border-color: var(--rose, #e08aa5); color: var(--rose, #e08aa5); }

          /* ---------- program log: the playlist itself, playable ---------- */
          .wl-log { list-style: none; margin: 22px 0 0; padding: 0; border-top: 1px solid rgba(232,244,255,.16); }
          .wl-slot-button {
            display: grid; grid-template-columns: 42px 50px minmax(0, 1fr) 16px; gap: 15px; align-items: stretch;
            width: 100%; padding: 15px 0; background: none; border: 0; border-bottom: 1px solid rgba(232,244,255,.08);
            color: var(--soft, rgba(232,244,255,.74)); font-family: inherit; font-size: .72rem; text-align: left;
            cursor: pointer; transition: color .16s ease, background .16s ease;
          }
          .wl-slot-button:hover { color: var(--cyc-white, #e8f4ff); background: linear-gradient(90deg, rgba(232,244,255,.035), transparent 72%); }
          .wl-slot-button:focus-visible { outline: 2px solid var(--amber, #ffb45e); outline-offset: 3px; }
          .wl-slot-num {
            display: block; padding-top: 2px; color: var(--rose, #e08aa5);
            font-family: var(--font-display, var(--stencil, serif)); font-size: 1.24rem; line-height: 1; letter-spacing: .08em;
          }
          .wl-slot-freq { display: block; padding-top: 5px; color: var(--amber, #ffb45e); font-size: .66rem; font-variant-numeric: tabular-nums; }
          .wl-slot-main { display: block; min-width: 0; }
          .wl-slot-title-row { display: flex; justify-content: space-between; gap: 16px; align-items: baseline; }
          .wl-slot-title {
            display: block; min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap;
            color: var(--cyc-white, #e8f4ff); font-family: var(--font-display, var(--stencil, serif));
            font-size: .98rem; font-weight: 400; letter-spacing: .1em; text-transform: uppercase;
          }
          .wl-slot-score { flex: 0 0 auto; color: var(--amber, #ffb45e); font-size: .62rem; white-space: nowrap; }
          .wl-slot-meta { display: flex; flex-wrap: wrap; gap: 5px 13px; margin-top: 5px; color: var(--soft, rgba(232,244,255,.74)); font-size: .62rem; font-variant-numeric: tabular-nums; }
          .wl-slot-meta .matched { color: #f0b5c7; }
          .wl-slot-reason { display: block; margin-top: 5px; color: var(--faint, rgba(232,244,255,.56)); font-size: .62rem; line-height: 1.45; }
          .wl-slot-rail { position: relative; display: block; width: 4px; justify-self: end; background: rgba(83,111,174,.2); }
          .wl-slot-rail-fill { position: absolute; bottom: 0; left: 0; width: 100%; background: linear-gradient(180deg, var(--amber, #ffb45e), var(--rose, #e08aa5)); }
          .wl-slot.break .wl-slot-num { color: var(--amber, #ffb45e); font-size: 1rem; }
          .wl-slot.break .wl-slot-title { color: var(--soft, rgba(232,244,255,.74)); font-size: .82rem; letter-spacing: .13em; }
          .wl-slot.break .wl-slot-rail { background: rgba(224,138,165,.14); }
          .wl-slot.break .wl-slot-rail-fill { background: var(--rose, #e08aa5); opacity: .72; }
          .wl-slot-button.current .wl-slot-num,
          .wl-slot-button.current .wl-slot-title,
          .wl-slot-button.current .wl-slot-freq { color: var(--amber, #ffb45e); }
          .wl-slot-button.current { background: linear-gradient(90deg, rgba(255,180,94,.055), transparent 76%); }
          .wl-log .log-empty { padding: 12px 2px; font-size: .66rem; color: var(--faint, rgba(232,244,255,.56)); }

          @media (max-width: 640px) {
            .wl-freq { font-size: 1.15rem; }
            .wl-vol { margin-left: 0; }
            .wl-slot-button { grid-template-columns: 32px 42px minmax(0, 1fr) 10px; gap: 9px; padding: 13px 0; }
            .wl-slot-num { font-size: 1rem; }
            .wl-slot-freq { font-size: .58rem; }
            .wl-slot-reason { display: none; }
          }
        CSS
      end
    end
  end
end
