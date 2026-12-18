# frozen_string_literal: true

# DIRECTION CONTRACT — Trip Stage
# THESIS: the listener experience as a triptych altarpiece. The three albums
# are the three leaves; the playing song lights its leaf's plate and deals its
# tarot card. Refuses the player-with-a-sidebar: the art leads, the interface
# is lettering on light.
# OWN-WORLD: the Lab's four stylesets (night / meantime / entropy / blind_love)
# as live-swappable token worlds; hairline media frame, stencil-or-display
# title, mono data, amber for what is live. No cards-as-chrome, no boxes.
# STORY: pick a leaf, the room re-lights in that album's world; the song's
# plate crossfades in and its card turns face-up; keys rate, rating feeds the
# private favorites and the generated lane.
# FIRST VIEWPORT: title over a framed 16:9 plate with the card standing at its
# right edge; running order at right; the triptych of leaves along the floor
# with the generated lane and private favorites as two small plates beyond.
# FORM: styleset-driven art player on the radio-player Stimulus brain.
module Triptych
  module Views
    class TripStage < Triptych::ApplicationComponent
      SLOT_ORDER = %w[mt bla ea custom favorites].freeze
      PRESET_KEYS = %w[mt bla ea].freeze
      DIAL_RANGE = (88.0..108.0)
      STATION_FREQ = { "mt" => 90.1, "bla" => 95.3, "ea" => 100.5, "custom" => 105.1, "favorites" => 107.5 }.freeze

      def initialize(slots:, sets:, set:, token:, gate: true)
        @gate = gate
        @slots = slots
        @sets = sets
        @locked = set
        @set = set || Triptych::Stylesets.fetch("night")
        @token = token
      end

      def view_template
        doctype
        html(lang: "en") do
          head { render_head }
          body { render_body }
        end
      end

      private

      # ── Data ────────────────────────────────────────────────────────────────

      def build_payload
        lanes = @slots.select(&:lane)
        syncs = Triptych::StageSync.build(lanes.map { |s| [s.key, s.lane.items.to_a] })
        lanes.map do |slot|
          preset = PRESET_KEYS.include?(slot.key)
          scheduled = Triptych::Radio::Schedule.for(slot.lane)
          scheduled = Triptych::StageSync.credits_last(scheduled) if preset
          items = scheduled.map { |s| item_json(s, slot.key, preset: preset, sync: syncs[s[:id]]) }
          { id: slot.lane.id, name: slot.lane.name, short: slot.label, slot: slot.key, set: slot.set, preset: preset,
            freq: station_freq(slot.key), dial: dial_pct(slot.key),
            cover: asset(Triptych::StageArt.cover(slot.key) || "artwork/album/triptych_spread.jpeg"), items: items }
        end
      end

      def item_json(slot, slot_key, preset: false, sync: nil)
        suit = Triptych::StageArt.suit_for(slot_key)
        art = slot[:kind] == "break" ? { plate: Triptych::StageArt.break_plate(suit), cards: [] } : Triptych::StageArt.for_song(slot[:title], suit: suit)
        {
          id: slot[:id], title: slot[:title], url: slot[:stream_url],
          duration: slot[:duration_sec] || slot[:duration], bpm: slot[:bpm], key: slot[:key],
          genres: slot[:genres], energy: slot[:energy], moods: slot[:moods], score: slot[:score],
          reason: slot[:reason], kind: slot[:kind], break_kind: slot[:break_kind], song_key: slot[:song_key],
          sync: sync, preview: slot[:preview] || false, num: (preset && slot[:kind] == "item" ? slot[:seq] : nil),
          art: art && { plate: asset(art[:plate]), cards: art[:cards].map { |c| c.merge(img: asset(c[:img]), thumb: asset(c[:thumb])) } }
        }
      end

      def station_freq(key) = "%.1f" % STATION_FREQ.fetch(key, 98.1)

      def dial_pct(key) = ((STATION_FREQ.fetch(key, 98.1) - DIAL_RANGE.begin) / (DIAL_RANGE.end - DIAL_RANGE.begin) * 100).round(2)

      def asset(path)
        path && view_context.image_path(path)
      rescue StandardError
        nil
      end

      def cardback
        asset(Triptych::StageArt::CARDBACK_THUMB) || asset(Triptych::StageArt::CARDBACK)
      end

      def index_for(slot)
        @slots.select(&:lane).index(slot)
      end

      def json(data) = ERB::Util.json_escape(data.to_json)

      def affects_json
        json(Triptych::Feedback::Rating::AFFECTS.map { |k, v| { key: k, emoji: v[:emoji], label: v[:label] } })
      end

      # ── Head ────────────────────────────────────────────────────────────────

      def render_head
        title { "Triptych — Stage" }
        meta(charset: "utf-8")
        meta(name: "viewport", content: "width=device-width, initial-scale=1")
        csrf_meta_tags
        csp_meta_tag
        link(rel: "preconnect", href: "https://fonts.googleapis.com")
        link(rel: "preconnect", href: "https://fonts.gstatic.com", crossorigin: true)
        link(rel: "stylesheet", href: @set.fonts_url, data_set_fonts: @set.key)
        link(rel: "stylesheet", href: "https://fonts.googleapis.com/css2?family=Jacques+Francois+Shadow&display=swap")
        meta(name: "turbo-visit-control", content: "reload")
        style { raw(Phlex::SGML::SafeValue.new(css)) }
        javascript_importmap_tags
      end

      # ── Body ────────────────────────────────────────────────────────────────

      def render_body
        div(class: "tp", data_set: @set.key, data_view: (@gate ? "gate" : "stage"),
            data_controller: "radio-player triptych--trip-stage",
            data_action: "radio-player:dial->triptych--trip-stage#dial",
            data_radio_player_payload_value: json(build_payload),
            data_radio_player_token_value: @token,
            data_radio_player_static_url_value: "/trip/radio/tuning_static",
            data_radio_player_affects_value: affects_json,
            data_radio_player_log_style_value: "rich",
            data_radio_player_stations_value: true,
            data_triptych__trip_stage_sets_value: json(@sets.to_h { |s| [s.key, s.fonts_url] }),
            data_triptych__trip_stage_set_value: @set.key,
            data_triptych__trip_stage_locked_value: @locked.present?,
            data_triptych__trip_stage_slots_value: json(SLOT_ORDER.map { |k| index_for(@slots.find { |s| s.key == k }) })) do
          audio(data_radio_player_target: "audio deckA", preload: "metadata")
          audio(data_radio_player_target: "deckB", preload: "metadata")
          div(hidden: true, data_radio_player_target: "bands")
          div(class: "tp-app") do
            render_ambient
            render_bar
            div(class: "tp-main") do
              render_stage
              render_order
            end
            render_leaves
            render_keys_hint
          end
          render_gate
        end
      end

      # ── Gate: page one of the stack — the three covers, full size ───────────

      def render_gate
        div(class: "tp-gate", data_triptych__trip_stage_target: "gate", role: "group", aria_label: "Choose an album") do
          div(class: "tp-band") do
            h1 { "WEAK LINK AND THE CHAINGANG" }
            div(class: "tp-band-line")
            div(class: "tp-presents") { "PRESENTS" }
            div(class: "tp-syzygy") { "SYZYGY" }
            div(class: "tp-gate-help") { "click once to preview the album's sound — click again to play it" }
          end
          div(class: "tp-gate-covers") do
            @slots.first(3).each_with_index do |slot, i|
              idx = index_for(slot)
              button(type: "button", class: "tp-cover", disabled: idx.nil?, data_slot: slot.key, data_set: slot.set,
                     data_triptych__trip_stage_target: "cover",
                     data_triptych__trip_stage_index_param: idx,
                     data_action: "triptych--trip-stage#pick",
                     aria_label: "#{slot.album} (#{i + 1})", aria_pressed: "false") do
                img(src: asset(Triptych::StageArt.cover(slot.key)), alt: "")
              end
            end
          end
          button(type: "button", class: "tp-enter", data_triptych__trip_stage_target: "enter",
                 data_action: "triptych--trip-stage#enter", tabindex: "-1") do
            span(class: "tp-enter-label", data_triptych__trip_stage_target: "enterLabel") { "enter" }
          end
        end
      end

      def render_ambient
        div(class: "tp-ambient", aria_hidden: "true") do
          img(alt: "", class: "on", src: asset("artwork/album/triptych_spread.jpeg"), data_triptych__trip_stage_target: "ambA")
          img(alt: "", data_triptych__trip_stage_target: "ambB")
        end
      end

      def render_bar
        header(class: "tp-bar") do
          button(type: "button", class: "tp-brand tp-covers", title: "Back to the covers",
                 data_action: "triptych--trip-stage#showGate") { "◂ TRIPTYCH" }
          div(class: "tp-lanes", role: "group", aria_label: "Lanes") do
            @slots.each_with_index do |slot, i|
              idx = index_for(slot)
              button(type: "button", class: "tp-lane", disabled: idx.nil?, data_slot: slot.key, data_set: slot.set,
                     data_triptych__trip_stage_target: "leaf",
                     data_triptych__trip_stage_index_param: idx,
                     data_action: "triptych--trip-stage#tune", title: "#{slot.album} (#{i + 1})") { slot.label }
            end
          end
          span(class: "tp-barband") { "Weak Link and the Chaingang" }
        end
      end

      # ── Stage: plate + card + readout + controls ────────────────────────────

      def render_stage
        section(class: "tp-stage", aria_label: "Now playing") do
          div(class: "tp-onair") do
            span(class: "tp-lamp", data_radio_player_target: "grilleGlow")
            span(class: "tp-onair-label") { "on air" }
            span(class: "tp-freq") do
              span(data_radio_player_target: "freq") { "—.—" }
              span(class: "tp-mhz") { "MHz" }
            end
          end

          h1(class: "tp-title", data_radio_player_target: "title", aria_live: "polite") { "choose a leaf" }
          div(class: "tp-sub") do
            span(data_radio_player_target: "lane") { "—" }
            span(class: "tp-dot") { "·" }
            span(data_radio_player_target: "clock") { "0:00 / 0:00" }
          end

          div(class: "tp-proscenium", data_radio_player_target: "dial") do
            div(class: "tp-static", data_radio_player_target: "static", style: "display:none")
            div(class: "tp-plate") do
              img(alt: "", class: "on", src: asset("artwork/album/triptych_spread.jpeg"), data_triptych__trip_stage_target: "plateA")
              img(alt: "", data_triptych__trip_stage_target: "plateB")
              div(class: "tp-plate-fx")
            end
            div(class: "tp-hand", data_triptych__trip_stage_target: "hand") do
              3.times do |i|
                div(class: "tp-card c#{i}", data_triptych__trip_stage_target: "card") do
                  div(class: "tp-card-inner") do
                    img(class: "tp-card-back", alt: "", src: cardback)
                    img(class: "tp-card-face", alt: "", data_triptych__trip_stage_target: "cardImg")
                  end
                end
              end
            end
            div(class: "tp-hand-names", data_triptych__trip_stage_target: "cardNames")
          end

          div(class: "tp-rule") do
            div(class: "tp-stations") do
              @slots.each_with_index do |slot, i|
                idx = index_for(slot)
                button(type: "button", class: "tp-station", disabled: idx.nil?, data_slot: slot.key, data_set: slot.set,
                       style: "left:#{dial_pct(slot.key)}%",
                       data_triptych__trip_stage_target: "leaf",
                       data_triptych__trip_stage_index_param: idx,
                       data_action: "triptych--trip-stage#tune", title: "#{slot.album} — #{station_freq(slot.key)} MHz (#{i + 1})") do
                  span(class: "tp-station-name") { slot.label }
                  span(class: "tp-station-freq") { station_freq(slot.key) }
                end
              end
            end
            div(class: "tp-ticks", aria_hidden: "true") do
              21.times { |i| span(class: i % 5 == 0 ? "tp-tick major" : "tp-tick") }
            end
            div(class: "tp-needle", data_radio_player_target: "needle")
          end
          button(type: "button", class: "tp-hairline", aria_label: "Seek", data_action: "click->radio-player#seek") do
            span(class: "tp-hairline-track")
            span(class: "tp-hairline-fill", data_radio_player_target: "progress")
          end

          div(class: "tp-controls") do
            div(class: "tp-transport") do
              button(type: "button", class: "tp-key", title: "Previous song (↑)", aria_label: "Previous",
                     data_action: "radio-player#prev") { "◂◂" }
              button(type: "button", class: "tp-key tp-play", title: "Play / pause (space)", aria_label: "Play or pause",
                     data_radio_player_target: "playBtn", data_action: "radio-player#toggle") { "▶" }
              button(type: "button", class: "tp-key", title: "Next song (↓)", aria_label: "Next",
                     data_action: "radio-player#next") { "▸▸" }
            end
            div(class: "tp-vol") do
              button(type: "button", class: "tp-mute", data_radio_player_target: "muteBtn",
                     data_action: "radio-player#mute") { "Volume" }
              input(type: "range", min: 0, max: 100, value: 80, class: "tp-vol-range", aria_label: "Volume",
                    data_radio_player_target: "volume", data_action: "input->radio-player#setVolume")
            end
          end

          div(class: "tp-fb") do
            button(type: "button", class: "tp-fbkey tp-reject", title: "Reject (x)",
                   data_radio_player_target: "rejectBtn", data_action: "radio-player#rateDown") { "Reject" }
            button(type: "button", class: "tp-fbkey tp-keep", title: "Keep (k)",
                   data_radio_player_target: "keepBtn", data_action: "radio-player#rateUp") { "Keep" }
            button(type: "button", class: "tp-fbkey tp-beloved", title: "Beloved (b) — feeds your favorites",
                   data_radio_player_target: "belovedBtn", data_action: "radio-player#rateFav") { "Beloved" }
            button(type: "button", class: "tp-fbkey", title: "How it hits you",
                   data_radio_player_target: "affectToggle", data_action: "radio-player#toggleAffectPanel") { "Feeling" }
            span(class: "tp-fbstate", data_radio_player_target: "fbState", aria_live: "polite") { " " }
          end
          div(class: "tp-affects", style: "display:none", data_radio_player_target: "affectPanel")
        end
      end

      def render_order
        aside(class: "tp-order", aria_label: "Running order") do
          div(class: "tp-order-head") { "Running order" }
          ul(class: "tp-log", data_radio_player_target: "log")
        end
      end

      # ── The triptych: three leaves + generated lane + private favorites ────

      def render_leaves
        nav(class: "tp-leaves", aria_label: "Lanes") do
          div(class: "tp-triptych") do
            @slots.first(3).each_with_index { |slot, i| leaf(slot, i + 1) }
          end
          div(class: "tp-extras") do
            plate(@slots[3], 4, "generated for you", Triptych::StageArt::CARDBACK_THUMB, "/trip/tarot", "draw a reading to generate your lane")
            plate(@slots[4], 5, "private", "artwork/album/cards/the_lovers.png", nil, "tap Beloved on any song to fill this")
          end
        end
      end

      def leaf(slot, n)
        idx = index_for(slot)
        button(type: "button", class: "tp-leaf", disabled: idx.nil?,
               data_slot: slot.key, data_set: slot.set,
               data_triptych__trip_stage_target: "leaf",
               data_triptych__trip_stage_index_param: idx,
               data_action: "triptych--trip-stage#tune",
               aria_label: "#{slot.album}: #{slot.lane ? "#{slot.lane.items.count} songs" : 'no lane found'} (#{n})") do
          img(src: asset(Triptych::StageArt.cover(slot.key)), alt: "", loading: "lazy")
          span(class: "tp-leaf-tag") do
            span(class: "tp-leaf-key") { slot.label }
            span(class: "tp-leaf-album") { slot.album }
            span(class: "tp-leaf-n") { slot.lane ? "#{slot.lane.items.count} songs" : "no lane" }
          end
        end
      end

      def plate(slot, n, tag, art, empty_href, empty_note)
        idx = index_for(slot)
        if idx
          button(type: "button", class: "tp-plate-tile", data_slot: slot.key, data_set: slot.set,
                 data_triptych__trip_stage_target: "leaf",
                 data_triptych__trip_stage_index_param: idx,
                 data_action: "triptych--trip-stage#tune",
                 aria_label: "#{slot.album}, #{tag} (#{n})") do
            img(src: asset(art), alt: "", loading: "lazy")
            span(class: "tp-leaf-tag") do
              span(class: "tp-leaf-key") { slot.label }
              span(class: "tp-leaf-album") { tag }
              span(class: "tp-leaf-n") { "#{slot.lane.items.count} songs" }
            end
          end
        else
          send(empty_href ? :a : :div, **{ class: "tp-plate-tile empty", href: empty_href }.compact) do
            img(src: asset(art), alt: "", loading: "lazy")
            span(class: "tp-leaf-tag") do
              span(class: "tp-leaf-key") { slot.label }
              span(class: "tp-leaf-album") { tag }
              span(class: "tp-leaf-n") { empty_note }
            end
          end
        end
      end

      def render_keys_hint
        footer(class: "tp-hint") do
          span { "space play · ↑/↓ song · ←/→ lane · 1–5 lane · k keep · b beloved · x reject · s style" }
          div(class: "tp-sets", role: "group", aria_label: "Visual style") do
            button(type: "button", class: "tp-set", aria_pressed: (@locked.blank?).to_s,
                   data_triptych__trip_stage_target: "setChip", data_set_key: "auto",
                   data_action: "triptych--trip-stage#pickSet", title: "Follow the album") { "auto" }
            @sets.each do |s|
              button(type: "button", class: "tp-set", aria_pressed: (@locked.present? && s.key == @set.key).to_s,
                     data_triptych__trip_stage_target: "setChip", data_set_key: s.key,
                     data_action: "triptych--trip-stage#pickSet", title: s.name) { s.key.tr("_", " ") }
            end
          end
          nav(class: "tp-devlinks", aria_label: "Development") do
            plain "dev:"
            a(href: "/trip/tarot") { "tarot" }
            a(href: "/trip/playlists") { "arranger" }
            a(href: "/trip/radio") { "radio" }
            a(href: "/trip/lab?set=#{@set.key}") { "lab" }
          end
        end
      end

      # ── CSS ─────────────────────────────────────────────────────────────────

      # Each styleset's :root token block is re-scoped to [data-set=key] so the
      # style can swap live (no reload — playback survives).
      def scoped_tokens
        @sets.map { |s| s.root_css.gsub(":root", %([data-set="#{s.key}"])) }.join("\n")
      end

      def css
        <<~CSS
          #{scoped_tokens}
          * { margin: 0; padding: 0; box-sizing: border-box; }
          html, body { background: #04040a; }
          body { line-height: 1.5; }
          button { font: inherit; color: inherit; background: none; border: 0; cursor: pointer; }
          audio { display: none; }

          /* per-set art treatment (tokens + a few art-only variables) */
          [data-set="night"]      { --art-filter: brightness(1); --art-fx: linear-gradient(to top, rgba(4,4,10,.55), transparent 40%); --halo: rgba(61,82,144,.55); }
          [data-set="meantime"]   { --art-filter: sepia(.38) contrast(1.06) saturate(1.05); --art-fx: radial-gradient(ellipse at 50% 120%, rgba(20,13,9,.7), transparent 60%), repeating-linear-gradient(0deg, rgba(0,0,0,.05) 0 1px, transparent 1px 3px); --halo: rgba(255,107,43,.35); }
          [data-set="entropy"]    { --art-filter: saturate(.78) contrast(1.12) hue-rotate(-8deg); --art-fx: repeating-linear-gradient(0deg, rgba(0,0,0,.22) 0 1px, transparent 1px 4px), linear-gradient(to top, rgba(0,0,0,.5), transparent 45%); --halo: rgba(120,200,170,.3); }
          [data-set="blind_love"] { --art-filter: saturate(1.2) contrast(1.04); --art-fx: radial-gradient(circle at 50% 0%, rgba(255,230,160,.18), transparent 55%), linear-gradient(to top, rgba(10,8,40,.55), transparent 45%); --halo: rgba(224,180,90,.45); }

          .tp { font-family: var(--font-mono); color: var(--cyc-white); font-size: var(--text-data); position: relative; min-height: 100vh; display: flex; flex-direction: column; overflow-x: hidden;
            background: var(--cyc-first); transition: background var(--cyc-duration) var(--cyc-ease); }
          .tp[data-playing="true"] { background: var(--cyc-dawn); }
          .tp-app { position: relative; z-index: 1; flex: 1; display: flex; flex-direction: column; }
          .tp-app > *:not(.tp-ambient) { position: relative; z-index: 1; }
          .tp[data-view="gate"] .tp-app { visibility: hidden; height: 100vh; overflow: hidden; }
          body:has(.tp[data-view="gate"]) { overflow: hidden; }

          /* gate: the three covers, full size; slides up and away on enter */
          .tp > .tp-gate { position: fixed; inset: 0; z-index: 50; background: var(--cyc-black); transition: transform 1.1s var(--cyc-ease), visibility 0s 1.1s; }
          .tp[data-view="stage"] > .tp-gate { transform: translateY(-101%); visibility: hidden; }
          .tp-gate-covers { display: flex; height: 100%; gap: 0; }
          .tp-cover { position: relative; flex: 1 1 0; overflow: hidden; cursor: pointer; filter: brightness(.82) saturate(.92); transition: filter .6s; }
          .tp-cover img { position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover; object-position: 50% 0; transform: scale(1.02); transition: transform 1.4s var(--cyc-ease); }
          .tp-cover:hover img { transform: scale(1.05); }
          .tp-cover::after { content: attr(data-key); position: absolute; z-index: 1; right: 14px; bottom: 12px; font-family: var(--font-mono); font-size: var(--text-micro); color: rgba(248,246,240,.55); }
          .tp-cover[disabled] { display: none; }
          .tp-gate[data-picked] .tp-cover { filter: brightness(.24) saturate(.45); }
          .tp-gate[data-picked] .tp-cover[aria-pressed="true"], .tp-cover:hover { filter: none; }
          .tp-enter { position: absolute; z-index: 2; bottom: 7vh; font-family: var(--font-mono); font-size: var(--text-cue); letter-spacing: .34em; text-transform: uppercase; color: var(--cyc-white); text-shadow: 0 0 14px rgba(0,0,0,.9), 0 0 34px var(--halo); opacity: 0; transform: translate(-50%, 18px); pointer-events: none; transition: opacity .5s, transform .5s var(--cyc-ease), color var(--cyc-duration-fast); }
          .tp-band { position: absolute; z-index: 1; top: 50%; left: 0; right: 0; transform: translateY(-58%); text-align: center; pointer-events: none;
            padding: 7vh 0 8vh; background: linear-gradient(to bottom, transparent, rgba(4,4,10,.8) 28%, rgba(4,4,10,.8) 72%, transparent); }
          .tp-band h1 { font-family: var(--font-display); font-weight: 700; font-size: clamp(1.6rem, 4.6vw, 3.6rem); letter-spacing: .22em;
            text-transform: uppercase; color: var(--cyc-white); text-shadow: 0 2px 22px rgba(0,0,0,.9), 0 0 60px var(--halo), 0 0 120px #000; }
          .tp-band-line { width: 34ch; max-width: 60vw; height: 1px; margin: 16px auto 12px; background: var(--amber); box-shadow: 0 0 12px var(--amber); }
          .tp-presents { font-family: var(--font-display); font-size: clamp(.85rem, 1.4vw, 1.2rem); letter-spacing: .5em; text-transform: uppercase; color: var(--cyc-white-dim); text-indent: .5em; }
          .tp-syzygy { margin-top: 3vh; font-family: 'Jacques Francois Shadow', var(--font-display); font-weight: 400; font-size: clamp(4rem, 11vw, 10.5rem); line-height: 1;
            letter-spacing: .16em; text-indent: .16em; text-transform: uppercase; color: var(--cyc-white);
            text-shadow: 0 0 10px var(--halo), 0 0 42px var(--halo), 0 2px 26px rgba(0,0,0,.95), 0 0 90px #000; }
          .tp-gate-help { margin-top: 5vh; font-size: var(--text-micro); letter-spacing: .18em; text-transform: uppercase; color: var(--cyc-white-dim); }
          .tp-enter::after { content: ""; display: block; height: 1px; margin-top: 10px; background: var(--amber); box-shadow: 0 0 12px var(--amber); }
          .tp-gate[data-picked] .tp-enter { opacity: 1; transform: translate(-50%, 0); pointer-events: auto; }
          .tp-enter:hover, .tp-enter:focus-visible { color: var(--amber); outline: none; }
          @media (max-width: 760px) { .tp-gate-covers { flex-direction: column; } .tp-enter { bottom: 5vh; } }

          .tp-lanes { display: flex; gap: 2px; }
          .tp-lane { padding: 6px 8px; font-size: var(--text-micro); letter-spacing: .14em; text-transform: uppercase; color: var(--cyc-white-dim); transition: color var(--cyc-duration-fast), text-shadow var(--cyc-duration-fast); }
          .tp-lane:hover:not(:disabled) { color: var(--cyc-white); }
          .tp-lane.active { color: var(--amber); text-shadow: 0 0 12px var(--amber); }
          .tp-lane:disabled { opacity: .3; cursor: default; }
          .tp-covers { cursor: pointer; }
          .tp-covers:hover { color: var(--cyc-white); }

          /* ambient light: the plate, blurred into the room */
          .tp-ambient { position: absolute !important; inset: 0; z-index: 0; overflow: hidden; pointer-events: none; }
          .tp-ambient img { position: absolute; inset: -12%; width: 124%; height: 124%; object-fit: cover; opacity: 0;
            filter: blur(48px) saturate(1.35) var(--art-filter); transition: opacity 1.4s var(--cyc-ease); }
          .tp-ambient img.on { opacity: .6; }
          .tp-ambient::after { content: ""; position: absolute; inset: 0;
            background: linear-gradient(to top, var(--cyc-black) 0%, color-mix(in srgb, var(--cyc-black) 30%, transparent) 40%, color-mix(in srgb, var(--cyc-black) 62%, transparent) 100%); }

          /* top bar */
          .tp-bar { display: flex; align-items: center; gap: var(--cyc-space-md); padding: var(--cyc-space-md) var(--cyc-space-lg); flex-wrap: wrap; }
          .tp-brand { font-family: var(--font-display); font-size: var(--text-micro); letter-spacing: .28em; color: var(--cyc-white-dim); }
          .tp-sets { display: flex; gap: var(--cyc-space-xs); flex-wrap: wrap; }
          .tp-set, .tp-devlinks a { font-size: var(--text-micro); text-transform: uppercase; letter-spacing: .14em; color: var(--cyc-white-dim);
            padding: 6px 8px; text-decoration: none; transition: color var(--cyc-duration-fast), text-shadow var(--cyc-duration-fast); }
          .tp-set:hover, .tp-devlinks a:hover { color: var(--cyc-white); }
          .tp-set[aria-pressed="true"] { color: var(--amber); text-shadow: 0 0 12px var(--amber); }
          .tp-barband { flex: 1; text-align: center; font-family: var(--font-display); font-weight: 700; font-size: clamp(.95rem, 1.8vw, 1.45rem); letter-spacing: .3em; text-transform: uppercase; color: var(--cyc-white); }

          /* layout */
          .tp-main { flex: 1; display: grid; grid-template-columns: minmax(0, 1fr) minmax(320px, 410px); gap: var(--cyc-space-xl);
            padding: var(--cyc-space-md) var(--cyc-space-lg) var(--cyc-space-lg); max-width: 2100px; width: 100%; margin: 0 auto; }
          .tp-stage { --stage-w: max(780px, min(1680px, calc((100vh - 600px) * 16 / 9 * 1.4))); min-width: 0; display: flex; flex-direction: column; }

          .tp-onair { display: flex; align-items: center; gap: var(--cyc-space-sm); color: var(--cyc-white-dim);
            font-size: var(--text-micro); letter-spacing: .18em; text-transform: uppercase; }
          .tp-lamp { width: 8px; height: 8px; border-radius: 50%; background: color-mix(in srgb, var(--cyc-white) 16%, transparent); transition: background .5s, box-shadow .5s; }
          .tp-lamp.on { background: var(--amber); box-shadow: 0 0 12px var(--amber); }
          .tp-freq { margin-left: auto; font-variant-numeric: tabular-nums; color: var(--cyc-white); letter-spacing: .08em; font-size: var(--text-cue); }
          .tp-mhz { margin-left: 6px; font-size: var(--text-micro); color: var(--cyc-white-dim); }

          .tp-title { font-family: var(--font-display); font-weight: 700; font-size: clamp(1.5rem, 3.6vw, 2.9rem); line-height: 1.08;
            letter-spacing: .14em; text-transform: uppercase; text-align: center; margin: var(--cyc-space-md) 0 var(--cyc-space-xs);
            text-wrap: balance; overflow-wrap: anywhere; text-shadow: 0 0 40px var(--halo); }
          .tp-sub { text-align: center; color: var(--cyc-white-dim); letter-spacing: .12em; text-transform: uppercase;
            font-size: var(--text-micro); font-variant-numeric: tabular-nums; margin-bottom: var(--cyc-space-md); }
          .tp-dot { margin: 0 var(--cyc-space-sm); }

          /* proscenium: the one framed rectangle */
          .tp-proscenium { position: relative; container-type: inline-size; width: 100%; max-width: var(--stage-w); margin: 0 auto; }
          .tp-plate { position: relative; aspect-ratio: 16 / 9; overflow: hidden; background: var(--cyc-black-2);
            border: 1px solid color-mix(in srgb, var(--cyc-white) 22%, transparent);
            box-shadow: 0 0 120px -10px var(--halo); }
          .tp-plate img { position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover; opacity: 0;
            filter: var(--art-filter); transform: scale(1.04); transition: opacity 1.1s var(--cyc-ease), transform 9s linear; }
          .tp-plate img.on { opacity: 1; transform: scale(1.0); }
          .tp-plate-fx { position: absolute; inset: 0; background: var(--art-fx); pointer-events: none; }
          .tp-static { position: absolute; inset: 0; z-index: 3; pointer-events: none; mix-blend-mode: screen; opacity: .5;
            background: repeating-linear-gradient(90deg, color-mix(in srgb, var(--amber) 14%, transparent) 0 1px, transparent 1px 3px);
            animation: tp-flicker .18s infinite; }
          @keyframes tp-flicker { 50% { opacity: .22; } }

          /* the hand: minor, court, major — dealt fanned at the plate's lower-right */
          .tp-hand { position: absolute; z-index: 2; right: -2%; bottom: calc(10cqw + 16px - 4cqw); width: 56%; aspect-ratio: 1.55 / 1; pointer-events: none;
            transform-origin: 100% 100%; transition: bottom 1.3s var(--cyc-ease), right 1.3s var(--cyc-ease), transform 1.3s var(--cyc-ease); }
          /* after the deal the hand tucks into the caption row beside the names, clear of the plate */
          .tp-hand.settled { right: 0; bottom: 0; transform: scale(.26); pointer-events: auto; }
          .tp-hand.settled:hover { transform: scale(.5); }
          .tp-card { position: absolute; bottom: 0; width: 40%; aspect-ratio: 3 / 4; perspective: 1000px;
            filter: drop-shadow(0 14px 30px rgba(0,0,0,.7)) drop-shadow(0 0 30px var(--halo)); transition: opacity .5s; }
          .tp-card.c0 { left: 0;   transform-origin: 80% 100%; --rot: -9deg; width: 36%; }
          .tp-card.c1 { left: 24%; transform-origin: 50% 100%; --rot: -2deg; width: 38%; }
          .tp-card.c2 { right: 0;  transform-origin: 20% 100%; --rot: 6deg;  width: 52%; z-index: 2; }
          .tp-card-inner { position: absolute; inset: 0; transform-style: preserve-3d; transform: rotateY(180deg) rotate(var(--rot));
            transition: transform .95s var(--cyc-ease); }
          .tp-card.up .tp-card-inner { transform: rotateY(0) rotate(var(--rot)); }
          .tp-card.c1 .tp-card-inner { transition-delay: .12s; }
          .tp-card.c2 .tp-card-inner { transition-delay: .24s; }
          .tp-card img { position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover; border-radius: 6px; backface-visibility: hidden; }
          .tp-card-back { transform: rotateY(180deg); }
          .tp-hand:not(.has-hand) { display: none; }
          .tp-hand-names { display: flex; justify-content: flex-start; align-items: baseline; gap: 4px var(--cyc-space-md); flex-wrap: nowrap; white-space: nowrap; overflow: hidden; min-height: 10cqw;
            margin-top: var(--cyc-space-md); padding-right: 22%;
            font-size: var(--text-micro); letter-spacing: .12em; text-transform: uppercase; color: var(--cyc-white-dim); }
          .tp-hand-names b { font-weight: 600; color: var(--cyc-white); }
          .tp-hand-names .stand { opacity: .7; }

          /* dial rule + seek */
          .tp-rule { position: relative; max-width: var(--stage-w); width: 100%; margin: var(--cyc-space-md) auto 0; height: 46px; }
          .tp-stations { position: absolute; inset: 0 0 18px 0; }
          .tp-station { position: absolute; bottom: 0; transform: translateX(-50%); display: flex; flex-direction: column; align-items: center; gap: 1px; padding: 2px 8px;
            color: var(--cyc-white-dim); transition: color var(--cyc-duration-fast), text-shadow var(--cyc-duration-fast); }
          .tp-station-name { font-family: var(--font-display); font-weight: 700; font-size: var(--text-micro); letter-spacing: .18em; text-transform: uppercase; }
          .tp-station-freq { font-size: var(--text-micro); font-variant-numeric: tabular-nums; opacity: .7; }
          .tp-station:hover:not(:disabled), .tp-station:focus-visible { color: var(--cyc-white); outline: none; }
          .tp-station.active { color: var(--amber); text-shadow: 0 0 12px var(--amber); }
          .tp-station:disabled { opacity: .3; cursor: default; }
          .tp-ticks { position: absolute; left: 0; right: 0; bottom: 0; display: flex; justify-content: space-between; align-items: flex-end; height: 14px; }
          .tp-tick { width: 1px; height: 5px; background: color-mix(in srgb, var(--cyc-white) 26%, transparent); }
          .tp-tick.major { height: 10px; background: color-mix(in srgb, var(--cyc-white) 46%, transparent); }
          .tp-needle { position: absolute; top: 0; bottom: -3px; left: 50%; width: 2px; background: var(--amber); pointer-events: none;
            box-shadow: 0 0 10px var(--amber); transition: left 1.2s var(--cyc-ease); }
          .tp-hairline { display: block; width: 100%; max-width: var(--stage-w); margin: 2px auto 0; padding: 9px 0; }
          .tp-hairline-track { display: block; position: relative; height: 1px; background: color-mix(in srgb, var(--cyc-white) 22%, transparent); }
          .tp-hairline-fill { position: absolute; left: 0; top: -.5px; height: 2px; width: 0; background: var(--rose-light); box-shadow: 0 0 10px var(--rose-light); }

          .tp-controls { display: flex; align-items: center; justify-content: center; gap: var(--cyc-space-xl); flex-wrap: wrap; margin-top: var(--cyc-space-sm); }
          .tp-transport { display: flex; gap: var(--cyc-space-md); align-items: center; }
          .tp-key { min-width: 48px; min-height: 44px; color: var(--cyc-white-dim); font-size: 1rem; letter-spacing: .1em; transition: color var(--cyc-duration-fast), text-shadow var(--cyc-duration-fast); }
          .tp-key:hover, .tp-key:focus-visible { color: var(--amber); text-shadow: 0 0 14px var(--amber); outline: none; }
          .tp-play { font-size: 1.5rem; color: var(--cyc-white); min-width: 64px; }
          .tp-vol { display: flex; align-items: center; gap: var(--cyc-space-sm); }
          .tp-mute { font-size: var(--text-micro); letter-spacing: .16em; text-transform: uppercase; color: var(--cyc-white-dim); padding: 8px 4px; }
          .tp-mute:hover { color: var(--amber); }
          .tp-vol-range { width: 100px; accent-color: var(--amber); }

          .tp-fb { display: flex; align-items: center; justify-content: center; gap: var(--cyc-space-xs); flex-wrap: wrap; margin-top: var(--cyc-space-sm); }
          .tp-fbkey { min-height: 40px; padding: 0 var(--cyc-space-md); font-size: var(--text-micro); letter-spacing: .18em; text-transform: uppercase;
            color: var(--cyc-white-dim); transition: color var(--cyc-duration-fast), text-shadow var(--cyc-duration-fast); }
          .tp-fbkey:hover, .tp-fbkey:focus-visible { color: var(--cyc-white); outline: none; text-shadow: 0 0 12px var(--cyc-white); }
          .tp-fbkey.active { color: var(--amber); text-shadow: 0 0 14px var(--amber); }
          .tp-fbkey:disabled { opacity: .3; cursor: default; }
          .tp-fbstate { min-width: 12ch; font-size: var(--text-micro); color: var(--rose-light); letter-spacing: .1em; }
          .tp-affects { display: flex; flex-wrap: wrap; justify-content: center; gap: var(--cyc-space-xs); margin-top: var(--cyc-space-xs); }
          .tp-affects .fb-affect-chip { padding: 6px 10px; font-size: var(--text-micro); letter-spacing: .06em; color: var(--cyc-white-dim);
            background: color-mix(in srgb, var(--cyc-black) 55%, transparent); border-radius: 999px; }
          .tp-affects .fb-affect-chip:hover, .tp-affects .fb-affect-chip.active { color: var(--amber); }

          /* running order (radio-player rich log) */
          .tp-order { min-width: 0; display: flex; flex-direction: column; }
          .tp-order-head { font-size: var(--text-micro); letter-spacing: .24em; text-transform: uppercase; color: var(--cyc-white-dim); padding-bottom: var(--cyc-space-sm); }
          .tp-log { list-style: none; max-height: min(64vh, 680px); overflow-y: auto; scrollbar-width: thin;
            scrollbar-color: color-mix(in srgb, var(--cyc-white) 25%, transparent) transparent; padding-right: var(--cyc-space-sm);
            mask-image: linear-gradient(to bottom, #000 calc(100% - 28px), transparent); }
          .tp-log .log-empty { padding: var(--cyc-space-md) 0; color: var(--cyc-white-dim); }
          .wl-slot-button { display: grid; grid-template-columns: 24px 40px minmax(0, 1fr) 4px; gap: 10px; width: 100%; padding: 13px 0; text-align: left;
            align-items: stretch; color: var(--cyc-white-dim); transition: color var(--cyc-duration-fast), background var(--cyc-duration-fast); }
          .wl-slot-button:hover { color: var(--cyc-white); background: linear-gradient(90deg, color-mix(in srgb, var(--cyc-white) 5%, transparent), transparent 75%); }
          .wl-slot-button:focus-visible { outline: none; background: linear-gradient(90deg, color-mix(in srgb, var(--amber) 14%, transparent), transparent 75%); }
          .tp-thumb { display: block; width: 100%; aspect-ratio: 3 / 4; object-fit: cover; border-radius: 3px; opacity: .72; transition: opacity var(--cyc-duration-fast); }
          .tp-thumb.none { visibility: hidden; }
          .wl-slot-button:hover .tp-thumb { opacity: 1; }
          .wl-slot-button.current { grid-template-columns: 24px 108px minmax(0, 1fr) 4px; align-items: start; }
          .wl-slot-button.current .tp-thumb { opacity: 1; border-radius: 5px; box-shadow: 0 8px 26px rgba(0,0,0,.6), 0 0 28px var(--halo); }
          .wl-slot-num { color: var(--rose-light); font-family: var(--font-display); font-size: 1.05rem; line-height: 1; padding-top: 2px; }
          .wl-slot-main { min-width: 0; }
          .wl-slot-title-row { display: flex; justify-content: space-between; gap: var(--cyc-space-md); align-items: baseline; }
          .wl-slot-title { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; color: var(--cyc-white); font-family: var(--font-display);
            font-size: .85rem; font-weight: 700; letter-spacing: .1em; text-transform: uppercase; }
          .wl-slot-score { flex: none; color: var(--amber); font-size: var(--text-micro); }
          .wl-slot-meta { display: flex; flex-wrap: wrap; gap: 2px 12px; margin-top: 4px; font-size: var(--text-micro); font-variant-numeric: tabular-nums; }
          .wl-slot-meta .matched { color: var(--rose-light); }
          .wl-slot-reason { display: block; margin-top: 4px; font-size: var(--text-micro); color: var(--cyc-white-dim); }
          .wl-slot-rail { position: relative; background: color-mix(in srgb, var(--cobalt) 40%, transparent); }
          .wl-slot-rail-fill { position: absolute; left: 0; bottom: 0; width: 100%; background: linear-gradient(180deg, var(--amber), var(--rose-light)); }
          .wl-slot.break .wl-slot-title { font-size: .7rem; color: var(--cyc-white-dim); }
          .wl-slot-button.current { background: linear-gradient(90deg, color-mix(in srgb, var(--amber) 12%, transparent), transparent 80%); }
          .wl-slot-button.current .wl-slot-num, .wl-slot-button.current .wl-slot-title { color: var(--amber); }

          /* the triptych: three leaves + generated lane + private favorites */
          .tp-leaves { display: flex; gap: var(--cyc-space-lg); align-items: flex-end; padding: var(--cyc-space-md) var(--cyc-space-lg) var(--cyc-space-lg);
            max-width: 1760px; width: 100%; margin: 0 auto; }
          .tp-triptych { flex: 1 1 auto; display: flex; gap: 2px; height: clamp(120px, 22vh, 200px); min-width: 0; }
          .tp-extras { flex: 0 0 auto; display: flex; gap: var(--cyc-space-md); height: clamp(120px, 22vh, 200px); align-items: flex-end; }
          .tp-leaf, .tp-plate-tile { position: relative; display: block; overflow: hidden; text-align: left; text-decoration: none;
            background: var(--cyc-black-2); transition: flex-grow .8s var(--cyc-ease), filter .6s var(--cyc-ease), box-shadow .6s var(--cyc-ease), transform .6s var(--cyc-ease); }
          .tp-leaf { flex: 1 1 0; filter: grayscale(.7) brightness(.55); }
          .tp-leaf:hover:not(:disabled), .tp-leaf:focus-visible { filter: grayscale(.2) brightness(.85); outline: none; }
          .tp-leaf.active { flex-grow: 2.4; filter: none; box-shadow: 0 0 60px -8px var(--halo); }
          .tp-leaf:disabled { cursor: default; opacity: .4; }
          .tp-leaf img, .tp-plate-tile img { position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover; }
          .tp-plate-tile { width: clamp(80px, 9vw, 130px); height: 100%; filter: grayscale(.6) brightness(.6); }
          .tp-plate-tile img { object-fit: cover; object-position: 50% 20%; }
          .tp-plate-tile:hover:not(.empty), .tp-plate-tile:focus-visible, .tp-plate-tile.active { filter: none; outline: none; }
          .tp-plate-tile.active { box-shadow: 0 0 50px -8px var(--amber); transform: translateY(-8px); }
          .tp-plate-tile.empty { filter: grayscale(1) brightness(.35); cursor: default; }
          a.tp-plate-tile.empty { cursor: pointer; }
          a.tp-plate-tile.empty:hover { filter: grayscale(.5) brightness(.6); }
          .tp-leaf-tag { position: absolute; left: 0; right: 0; bottom: 0; display: flex; flex-direction: column; gap: 1px; padding: var(--cyc-space-sm) var(--cyc-space-sm) var(--cyc-space-sm);
            background: linear-gradient(to top, rgba(0,0,0,.82), transparent); }
          .tp-leaf-key { font-family: var(--font-display); font-weight: 700; letter-spacing: .16em; font-size: var(--text-cue); color: var(--cyc-white); }
          .tp-leaf-album, .tp-leaf-n { font-size: var(--text-micro); letter-spacing: .1em; text-transform: uppercase; color: var(--cyc-white-dim); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
          .tp-leaf.active .tp-leaf-key, .tp-plate-tile.active .tp-leaf-key { color: var(--amber); }
          .tp-plate-tile .tp-leaf-n { white-space: normal; line-height: 1.25; }

          .tp-hint { display: flex; align-items: baseline; justify-content: space-between; gap: var(--cyc-space-lg); flex-wrap: wrap; padding: 0 var(--cyc-space-lg) var(--cyc-space-md); color: var(--cyc-white-dim); font-size: var(--text-micro); letter-spacing: .12em; text-transform: uppercase; }
          .tp-hint .tp-sets { gap: 0; }
          .tp-devlinks { display: flex; gap: var(--cyc-space-sm); opacity: .7; }
          .tp-devlinks a { text-decoration: none; font-size: var(--text-micro); letter-spacing: .12em; color: var(--cyc-white-dim); }
          .tp-devlinks a:hover { color: var(--amber); }

          @media (max-width: 960px) {
            .tp-main { grid-template-columns: 1fr; gap: var(--cyc-space-lg); }
            .tp-log { max-height: 46vh; }
            .tp-leaves { flex-direction: column; align-items: stretch; }
            .tp-extras { height: 120px; justify-content: flex-start; }
            .tp-plate-tile { width: 42%; max-width: 160px; }
            .tp-hand { width: 66%; right: 0; }
            .tp-hand-names { padding-right: 30%; }
            .tp-hint { display: none; }
          }
          @media (prefers-reduced-motion: reduce) {
            .tp *, .tp *::before, .tp *::after { transition-duration: .01ms !important; animation: none !important; }
            .tp-plate img { transform: none; }
          }
        CSS
      end
    end
  end
end
