# frozen_string_literal: true

# DIRECTION CONTRACT — Tarot Player
# THESIS: The reading is a sequence of lighting cues. One card at a time owns
# the proscenium; the room takes that card's phase light and the tracks it
# governs hang beside it. Refuses the card-grid "reading result" page.
# OWN-WORLD: Night Cyclorama phase light (night → cobalt → rose → day →
# blackout) behind a single letterboxed card frame, stencil cue names, mono
# data, a hairline cue rail, four houselights for the deal. Amber only for the
# armed cue, the chosen card, and the act of drawing or generating.
# STORY: Pick a deck, turn one of four cards, read the spread cue by cue,
# commit it to a lane, then take the next move from the houselights.
# FIRST VIEWPORT: four face-down cards across the stage with the deck line
# above and the amber Draw action beneath; once drawn, the anchor card fills
# the frame at left with its cue annotation at right and the cue rail below.
# FORM: proscenium reveal (structure 5 of 7; seed bda21b24) staged inside the
# established Night Cyclorama world.

module Triptych
  module Views
    class TarotPlayer < Triptych::ApplicationComponent
      PHASE_LIGHT = {
        "night" => "night",
        "opening" => "night",
        "rising_action" => "first-light",
        "midpoint" => "rose-dawn",
        "falling_action" => "rose-dawn",
        "climax" => "white-day",
        "resolution" => "blackout"
      }.freeze
      ROMAN = %w[I II III IV V VI VII].freeze

      def initialize(deck:, deck_meta:, mode:, seed:, offers:, reading:, daily_spread:, generated_lane:,
                     deal:, ratings:, token:, notice: nil, alert: nil)
        @deck = deck
        @deck_meta = deck_meta
        @mode = mode
        @seed = seed
        @offers = offers
        @reading = reading
        @daily_spread = daily_spread
        @lane = generated_lane
        @deal = deal
        @ratings = ratings
        @token = token
        @notice = notice
        @alert = alert
      end

      def view_template
        doctype
        html(lang: "en") do
          head do
            title { "Tarot Audio" }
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
            div(class: "cyc", aria_hidden: "true") do
              %w[night first-light rose-dawn white-day blackout].each { |light| div(class: "light light-#{light}") }
            end
            div(class: "tarot-page") do
              render_nav
              render_deck_line
              render_flash
              @reading ? render_reading : render_draw
              render_floor
            end
          end
        end
      end

      private

      # ---------- chrome ----------

      def render_nav
        nav(class: "topnav", aria_label: "Triptych") do
          a(href: "/trip", class: "brand") { "TRIPTYCH" }
          div(class: "navlinks") do
            a(href: "/trip/playlists") { "Arranger" }
            a(href: "/trip/radio") { "Wireless" }
            a(href: "/trip/readings") { "Readings" }
            a(href: "/trip/tarot", class: "active", aria_current: "page") { "Tarot" }
            a(href: "/trip/almanac") { "Almanac" }
            a(href: "/trip/hexagram") { "Hexagram" }
          end
        end
      end

      def render_deck_line
        header(class: "deck-line") do
          h1 { "Tarot Audio" }
          div(class: "deck-picker", role: "group", aria_label: "Deck") do
            span(class: "micro") { "deck" }
            decks.each do |key, label|
              a(href: "/trip/tarot?#{query(deck: key, new: 1, mode: (@mode == 'practice' ? 'practice' : nil))}",
                class: class_names("deck-link", active: key == @deck),
                aria_current: (key == @deck ? "true" : nil)) { label }
            end
          end
          div(class: "day-state") do
            span(class: "micro") { "today" }
            if @daily_spread
              a(href: "/trip/tarot?#{query(deck: spread_deck(@daily_spread), spread_id: @daily_spread.id)}") do
                "drawn #{@daily_spread.drawn_at.localtime.strftime('%H:%M')} · #{@daily_spread.anchor_card_name}"
              end
            else
              span { "undrawn" }
            end
            a(href: "/trip/tarot?#{query(deck: @deck, new: 1, mode: 'practice')}", class: "practice-link") { "practice draw" }
          end
        end
      end

      def render_flash
        return if @notice.blank? && @alert.blank?

        p(class: class_names("flash", alert: @alert.present?), role: (@alert.present? ? "alert" : "status")) do
          @alert.presence || @notice
        end
      end

      # ---------- the draw ----------

      def render_draw
        section(class: "draw", aria_labelledby: "draw-heading") do
          div(class: "draw-head") do
            h2(id: "draw-heading", class: "cue-label") do
              @mode == "daily" ? "The draw · today's spread" : "The draw · practice reading"
            end
            span(class: "data") { draw_caption }
          end

          if @offers.empty?
            p(class: "empty") { "This deck has no playable cards in app/assets/images/cards." }
            return
          end

          form(action: "/trip/tarot/draw", method: "post", class: "draw-form", data: { turbo: "false" }) do
            input(type: "hidden", name: "authenticity_token", value: @token)
            input(type: "hidden", name: "deck", value: @deck)
            input(type: "hidden", name: "mode", value: @mode)
            input(type: "hidden", name: "seed", value: @seed)
            fieldset(class: "offer-row") do
              legend(class: "sr-only") { "Choose one of four cards" }
              @offers.each_with_index { |card, idx| render_offer(card, idx) }
            end
            div(class: "draw-actions") do
              button(type: "submit", class: "act") { @mode == "daily" ? "Draw today's spread" : "Draw practice spread" }
              if @mode == "practice" || @deck != "standard"
                a(href: "/trip/tarot?#{query(deck: @deck, mode: @mode, new: 1, seed: (@seed.to_i + 7919) % 1_000_000)}", class: "quiet-link") { "reshuffle offers" }
              end
            end
          end
        end
      end

      def render_offer(card, idx)
        value_name = album? ? "album_card" : "anchor"
        value = album? ? card[:slug] : card[:name]
        id = "offer-#{idx}"
        div(class: "offer") do
          input(type: "radio", id: id, name: value_name, value: value, required: true, class: "offer-input")
          label(for: id, class: "offer-card") do
            span(class: "flipper") do
              span(class: "face back") do
                back = Triptych::Divination::CardArt.card_back
                back ? img(src: image(back), alt: "", loading: "lazy") : span(class: "back-glyph") { "✶" }
              end
              span(class: "face front") do
                art = card[:image]
                art ? img(src: image(art), alt: card[:name], loading: "lazy") : span(class: "plate-name") { card[:name] }
              end
            end
            span(class: "offer-caption") do
              span(class: "micro") { ROMAN[idx] }
              strong { card[:name] }
              small { offer_note(card) }
            end
          end
        end
      end

      def offer_note(card)
        return Array(card[:keywords]).first(3).join(" · ") unless album?

        bits = ["resonates #{card[:arcana]}"]
        bits << "song card" if card[:song_key]
        bits.join(" · ")
      end

      def draw_caption
        base = album? ? "#{@deck_meta[:album]} deck · #{@deck_meta[:station]}" : "major arcana"
        "#{base} · turn a card, then draw"
      end

      # ---------- the reading ----------

      def render_reading
        cards = @reading.phase_cards
        section(class: "reading", aria_labelledby: "reading-heading") do
          div(class: "reading-head") do
            h2(id: "reading-heading", class: "cue-label") do
              "#{@reading.practice? ? 'Practice reading' : "Today's spread"} · #{@reading.alignment}"
            end
            span(class: "data") { [@reading.spread_data["alignment_description"], "#{cards.size} cues"].compact.join(" · ") }
          end

          cards.each_with_index do |card, idx|
            input(type: "radio", name: "cue", id: "cue-#{idx}", class: "cue-input sr-only", checked: idx.zero?,
                  aria_label: "Cue #{idx + 1}: #{phase_label(card.phase)}, #{card.card_name}")
          end

          div(class: "stage") do
            cards.each_with_index { |card, idx| render_cue_panel(card, idx) }
          end

          div(class: "cue-rail", role: "group", aria_label: "Cue rail — arrow keys step through the reading") do
            span(class: "rail-line", aria_hidden: "true")
            cards.each_with_index do |card, idx|
              label(for: "cue-#{idx}", class: "cue-tick", data: { cue: idx }) do
                span(class: "tick-dot", aria_hidden: "true")
                span(class: "tick-num") { "Cue #{idx + 1}" }
                span(class: "tick-phase") { phase_label(card.phase) }
                span(class: "tick-card") { card.card_name }
              end
            end
          end

          if @lane
            render_embedded_wireless
            render_running_order(cards)
          else
            render_generate
          end
          render_deal if @lane
        end
      end

      def render_cue_panel(card, idx)
        album_card = idx.zero? ? @reading.spread_data["album_card"].presence : nil
        art = album_card ? album_card["image"] : Triptych::Divination::CardArt.standard_path(card_hash(card))
        name = album_card ? album_card["name"] : card.card_name
        div(class: "cue-panel", data: { cue: idx }) do
          figure(class: "proscenium") do
            if art
              img(src: image(art), alt: "#{name}#{card.reversed? ? ', reversed' : ''}", class: class_names(reversed: card.reversed? && album_card))
            else
              span(class: "plate-name") { name }
            end
          end
          div(class: "annotation") do
            span(class: "micro") { "cue #{idx + 1} · #{phase_label(card.phase)}" }
            h3(class: "card-title") { name }
            if album_card
              p(class: "data") { "#{album_card['album']} deck · resonates #{card.card_name}#{album_card['song_key'] ? ' · song card — locked into the lane' : ''}" }
            end
            p(class: "orientation") { card.reversed? ? "reversed" : "upright" }
            meanings = card_meanings(card)
            p(class: "meanings") { meanings.join(" · ") } if meanings.any?
            dl(class: "directive") do
              directive_rows(card).each do |term, value|
                div do
                  dt { term }
                  dd { value }
                end
              end
            end
            render_cue_tracks(card) if @lane
          end
        end
      end

      def render_cue_tracks(card)
        tracks = lane_items.select { |item| item.effective_snapshot["tarot_phase"] == card.phase && item.effective_snapshot["tarot_card"] == card.card_name }
        div(class: "cue-tracks") do
          span(class: "micro") { "governs #{tracks.size} #{tracks.size == 1 ? 'track' : 'tracks'}" }
          if tracks.any?
            ol do
              tracks.each do |item|
                li do
                  span { item.effective_snapshot["title"].presence || item.name }
                  tag = item.effective_snapshot["overlay"]
                  small(class: class_names("tag", lock: tag.to_s.include?("lock"))) { tag } if tag.present?
                end
              end
            end
          else
            p(class: "data") { "No qualifying track for this cue." }
          end
        end
      end

      def render_generate
        form(action: "/trip/tarot/playlist", method: "post", class: "generate", data: { turbo: "false" }) do
          input(type: "hidden", name: "authenticity_token", value: @token)
          input(type: "hidden", name: "spread_id", value: @reading.id)
          input(type: "hidden", name: "deck", value: @deck)
          input(type: "hidden", name: "ratings", value: "0")
          label(class: "ratings-toggle") do
            input(type: "checkbox", name: "ratings", value: "1", checked: true)
            span { "honor ratings" }
            small { "#{@ratings[:favs]} beloved lock · #{@ratings[:downs]} rejected drop" }
          end
          button(type: "submit", class: "act") { "Generate playlist" }
          span(class: "data") { "each cue governs its stretch of the lane" }
        end
      end

      def render_embedded_wireless
        section(class: "wireless-embed", aria_labelledby: "wl-heading") do
          h2(id: "wl-heading", class: "cue-label") { "The wireless" }
          render Triptych::Views::EmbeddedWireless.new(lane: @lane, token: @token, generated_label: "the reading")
        end
      end

      def render_running_order(cards)
        section(class: "running-order", aria_labelledby: "ro-heading") do
          div(class: "ro-head") do
            h2(id: "ro-heading", class: "cue-label") { "Running order" }
            span(class: "data") { "#{@lane.name} · #{lane_items.size} tracks · #{overlay_line}" }
            a(href: "/trip/radio?lane_id=#{@lane.id}", class: "act-link") { "Tune the wireless" }
          end
          ol(class: "ro-list") do
            current = nil
            lane_items.each_with_index do |item, idx|
              snap = item.effective_snapshot
              cue_key = [snap["tarot_phase"], snap["tarot_card"]]
              if snap["tarot_card"].present? && cue_key != current
                current = cue_key
                cue_idx = cards.index { |c| c.phase == snap["tarot_phase"] && c.card_name == snap["tarot_card"] }
                li(class: "ro-cue") { "cue #{cue_idx.to_i + 1} · #{phase_label(snap['tarot_phase'])} · #{snap['tarot_card']}" }
              elsif snap["deal_role"].present? && current != :deal
                current = :deal
                li(class: "ro-cue") { "dealt from the houselights" }
              end
              li(class: "ro-track") do
                span(class: "ro-n") { (idx + 1).to_s.rjust(2, "0") }
                span(class: "ro-title") { snap["title"].presence || item.name }
                span(class: "ro-meta") { [format_duration(snap["duration_sec"]), snap["bpm"] && "#{snap['bpm'].to_f.round}bpm", snap["key"]].compact.join(" · ") }
                tag = snap["overlay"].presence || snap["deal_role"].presence
                span(class: class_names("tag", lock: tag.to_s.include?("lock"))) { tag.to_s }
              end
            end
          end
        end
      end

      def render_deal
        section(id: "deal", class: "deal", aria_labelledby: "deal-heading") do
          div(class: "deal-head") do
            h2(id: "deal-heading", class: "cue-label") { "The deal" }
            last = lane_items.last
            span(class: "data") { "next move from #{last&.effective_snapshot&.dig('title') || 'the last track'}" }
          end
          div(class: "houselights") do
            @deal.each do |candidate|
              div(class: class_names("houselight", empty: candidate.empty?)) do
                span(class: "lamp", aria_hidden: "true")
                span(class: "micro role") { candidate.role }
                if candidate.empty?
                  strong { "—" }
                  small { candidate.reason }
                else
                  strong { candidate.title }
                  small { candidate.reason }
                  form(action: "/trip/tarot/deal", method: "post", data: { turbo: "false" }) do
                    input(type: "hidden", name: "authenticity_token", value: @token)
                    input(type: "hidden", name: "lane_id", value: @lane.id)
                    input(type: "hidden", name: "spread_id", value: @reading.id)
                    input(type: "hidden", name: "deck", value: @deck)
                    input(type: "hidden", name: "audio_profile_id", value: candidate.profile.id)
                    input(type: "hidden", name: "role", value: candidate.role)
                    button(type: "submit", class: "lamp-act", aria_label: "Add #{candidate.title} to the lane as #{candidate.role}") { "add to lane" }
                  end
                end
              end
            end
          end
        end
      end

      def render_floor
        footer(class: "floor") do
          span { floor_line }
          a(href: "/trip/radio/breaks") { "break library" }
          a(href: "/trip/playlists") { "arranger" }
        end
      end

      # ---------- helpers ----------

      def decks
        [["standard", "Standard"]] + Triptych::Divination::AlbumDeck::DECKS.map { |key, meta| [key, meta[:album]] }
      end

      def album?
        @deck != "standard" && @deck_meta.present?
      end

      def spread_deck(spread)
        spread.spread_data["deck"].presence || "standard"
      end

      def lane_items
        @lane_items ||= @lane ? @lane.items.to_a : []
      end

      def card_hash(card)
        { name: card.card_name, suit: card.suit, reversed: card.reversed? }
      end

      def card_meanings(card)
        stored = Array(@reading.spread_data["all_cards"]).find { |row| row["name"] == card.card_name }
        list = if stored
          card.reversed? ? stored["reversed_meanings"] : stored["upright_meanings"]
        end
        list ||= WritersRoom::Engines::Divination::TarotData.find_by_name(card.card_name)&.dig(card.reversed? ? :reversed : :upright)
        Array(list).first(5)
      end

      def directive_rows(card)
        query = card.phase_query.to_h
        axis = card.axis.to_h
        rows = []
        energy = query["energy"].to_h
        if energy["min"] && energy["max"] && energy["min"].to_f > energy["max"].to_f
          rows << ["energy", "card wants ≥ #{energy['min']}, phase caps ≤ #{energy['max']} — relaxed fit"]
        elsif energy["min"] || energy["max"]
          rows << ["energy", [energy["min"] && "≥ #{energy['min']}", energy["max"] && "≤ #{energy['max']}"].compact.join(" · ")]
        end
        rows << ["voice", "required"] if query["require_vocal"] == true
        rows << ["voice", "instrumental preferred"] if query["prefer_instrumental"] == true
        rows << ["domain", axis["domain"].to_s] if axis["domain"].present?
        rows << ["selects", axis["selects"].to_s] if axis["selects"].present?
        rows << ["density", axis["density"].to_s] if axis["density"].present?
        terms = Array(query["mood_words"]).first(4)
        rows << ["terms", terms.join(" · ")] if terms.any?
        rows << ["governs", "the catalog at large"] if rows.empty?
        rows
      end

      def phase_label(phase)
        phase.to_s.tr("_", " ")
      end

      def overlay_line
        summary = @lane.read_data("ratings_overlay").to_h
        return "ratings ignored" if summary["honored"] == false
        return "no ratings in play" unless summary["active"]

        "#{summary['locked']} fav locked · #{summary['dropped']} dropped · #{summary['filled']} filled"
      end

      def floor_line
        if @lane
          "#{lane_items.size} tracks on air-ready lane · #{@reading.phase_cards.size} cues"
        elsif @reading
          "reading drawn · not yet a lane"
        else
          "#{@ratings[:favs]} beloved · #{@ratings[:downs]} rejected — ratings shape every divination lane"
        end
      end

      def image(path)
        view_context.image_path(path)
      end

      def query(params)
        params.compact.to_query
      end

      def format_duration(seconds)
        total = seconds.to_i
        return nil unless total.positive?

        Kernel.format("%d:%02d", total / 60, total % 60)
      end

      def cue_css
        return "" unless @reading

        cards = @reading.phase_cards
        rules = cards.each_with_index.map do |card, idx|
          light = PHASE_LIGHT[card.phase.to_s] || "night"
          <<~RULE
            body:has(#cue-#{idx}:checked) .cue-panel[data-cue="#{idx}"] { display: grid; }
            body:has(#cue-#{idx}:checked) .cue-tick[data-cue="#{idx}"] { color: var(--cyc-white); }
            body:has(#cue-#{idx}:checked) .cue-tick[data-cue="#{idx}"] .tick-dot { background: var(--amber); box-shadow: 0 0 18px 4px rgba(255,180,94,.45); }
            body:has(#cue-#{idx}:focus-visible) .cue-tick[data-cue="#{idx}"] .tick-num { color: var(--amber); }
            body:has(#cue-#{idx}:checked) .light-#{light} { opacity: 1; }
          RULE
        end
        rules.join
      end

      def css
        <<~CSS + cue_css
          :root {
            --cyc-black: #04040a; --night: #060714; --cobalt-deep: #101a3c; --cobalt: #2a3a6f;
            --cobalt-light: #8a9be0; --rose-deep: #5b2c46; --rose: #e08aa5; --amber: #ffb45e;
            --cyc-white: #e8f4ff; --day: #e8e4d8;
            --soft: rgba(232,244,255,.74); --faint: rgba(232,244,255,.56);
            --stencil: "Saira Stencil One", Impact, sans-serif;
            --mono: "IBM Plex Mono", ui-monospace, monospace;
            --ease: cubic-bezier(.16, 1, .3, 1);
          }
          * { box-sizing: border-box; }
          html { background: var(--cyc-black); }
          body { margin: 0; min-height: 100vh; color: var(--cyc-white); font-family: var(--mono); font-variant-numeric: tabular-nums; background: var(--cyc-black); }
          a { color: inherit; }
          .sr-only { position: absolute; width: 1px; height: 1px; padding: 0; margin: -1px; overflow: hidden; clip: rect(0 0 0 0); white-space: nowrap; border: 0; }

          /* the cyclorama — phase light states, one lit at a time */
          .cyc { position: fixed; inset: 0; z-index: 0; pointer-events: none; }
          .light { position: absolute; inset: 0; opacity: 0; transition: opacity 1.4s var(--ease); }
          .light-night { opacity: 1; background: radial-gradient(120% 46% at 50% 100%, rgba(42,58,111,.55), transparent 62%), linear-gradient(180deg, #04040a 0%, #060714 70%, #0b1230 100%); }
          .light-first-light { background: radial-gradient(130% 55% at 50% 100%, rgba(42,58,111,.9), transparent 66%), linear-gradient(180deg, #04040a 0%, #060714 40%, #101a3c 100%); }
          .light-rose-dawn { background: radial-gradient(120% 50% at 50% 100%, rgba(42,58,111,.85), transparent 60%), radial-gradient(90% 60% at 50% 70%, rgba(224,138,165,.28), transparent 70%), linear-gradient(180deg, #060714 0%, #33204a 52%, #5b2c46 100%); }
          .light-white-day { background: radial-gradient(110% 40% at 50% 104%, rgba(232,228,216,.62), transparent 64%), radial-gradient(100% 60% at 50% 80%, rgba(224,138,165,.35), transparent 72%), linear-gradient(180deg, #120b1c 0%, #33204a 46%, #5b2c46 82%, #8d5b6c 100%); }
          .light-blackout { background: #04040a; }
          body:has(.cue-input:checked) .light-night { opacity: 0; }

          .tarot-page { position: relative; z-index: 1; width: min(1360px, calc(100% - 40px)); margin: 0 auto; padding-bottom: 40px; }
          .micro { display: block; font-size: .625rem; font-weight: 600; letter-spacing: .14em; text-transform: uppercase; color: var(--faint); }
          .data { font-size: .6875rem; line-height: 1.5; color: var(--soft); }
          .cue-label { margin: 0; font-family: var(--stencil); font-weight: 400; font-size: .8rem; letter-spacing: .2em; text-transform: uppercase; }

          .topnav { display: flex; align-items: center; justify-content: space-between; gap: 24px; padding: 18px 0 14px; }
          .brand { font-family: var(--stencil); letter-spacing: .24em; text-decoration: none; }
          .navlinks { display: flex; gap: 18px; flex-wrap: wrap; }
          .navlinks a { font-size: .66rem; letter-spacing: .14em; text-transform: uppercase; text-decoration: none; color: var(--faint); padding: 6px 0; transition: color .2s ease; }
          .navlinks a:hover, .navlinks a.active { color: var(--amber); }

          .deck-line { display: grid; grid-template-columns: auto 1fr auto; align-items: end; gap: 32px; padding: 26px 0 18px; }
          h1 { margin: 0; font-family: var(--stencil); font-weight: 400; font-size: clamp(1.75rem, 5vw, 2.6rem); line-height: 1; letter-spacing: .2em; text-transform: uppercase; }
          .deck-picker, .day-state { display: flex; align-items: baseline; flex-wrap: wrap; gap: 6px 18px; }
          .deck-picker .micro, .day-state .micro { margin-right: 2px; }
          .deck-link { font-size: .72rem; letter-spacing: .1em; text-transform: uppercase; text-decoration: none; color: var(--faint); padding: 6px 0; background: linear-gradient(var(--cyc-white), var(--cyc-white)) left bottom / 0 1px no-repeat; transition: color .2s ease, background-size .4s var(--ease); }
          .deck-link:hover { color: var(--cyc-white); background-size: 100% 1px; }
          .deck-link.active { color: var(--cyc-white); background-size: 100% 1px; }
          .day-state { justify-content: flex-end; font-size: .6875rem; color: var(--soft); }
          .day-state a { text-decoration: none; }
          .day-state a:hover { color: var(--cyc-white); }
          .practice-link { color: var(--cobalt-light); }

          .flash { margin: 0 0 18px; font-size: .75rem; color: var(--cyc-white); padding-left: 14px; background: linear-gradient(var(--cobalt-light), var(--cobalt-light)) left center / 1px 100% no-repeat; }
          .flash.alert { color: #ffc4d4; background-image: linear-gradient(var(--rose), var(--rose)); }

          /* the draw */
          .draw { padding: 10px 0 24px; }
          .draw-head, .reading-head, .ro-head, .deal-head { display: flex; align-items: baseline; flex-wrap: wrap; gap: 8px 20px; margin-bottom: 18px; }
          .offer-row { border: 0; margin: 0; padding: 0; display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: clamp(14px, 2.4vw, 36px); }
          .offer { position: relative; }
          .offer-input { position: absolute; opacity: 0; pointer-events: none; }
          .offer-card { display: grid; gap: 14px; cursor: pointer; perspective: 1400px; }
          .flipper { position: relative; display: block; aspect-ratio: 3 / 4.25; transform-style: preserve-3d; transition: transform .9s var(--ease), filter .6s ease; filter: brightness(.82); }
          .face { position: absolute; inset: 0; backface-visibility: hidden; overflow: hidden; border-radius: 10px; background: var(--night); display: grid; place-items: center; }
          .face img { width: 100%; height: 100%; object-fit: cover; display: block; }
          .front { transform: rotateY(180deg); }
          .back-glyph, .plate-name { font-family: var(--stencil); letter-spacing: .2em; text-transform: uppercase; color: var(--soft); text-align: center; padding: 20px; }
          .offer-card:hover .flipper { filter: brightness(1); transform: translateY(-6px); }
          .offer-input:checked + .offer-card .flipper { transform: rotateY(180deg) translateY(-10px); filter: brightness(1.05) drop-shadow(0 18px 34px rgba(255,180,94,.28)); }
          .offer-input:focus-visible + .offer-card .flipper { filter: brightness(1.1) drop-shadow(0 0 22px rgba(255,180,94,.55)); }
          .offer-caption { display: grid; gap: 3px; min-height: 3.6em; opacity: .42; transition: opacity .4s ease; }
          .offer-caption strong { font-family: var(--stencil); font-weight: 400; font-size: .78rem; letter-spacing: .18em; text-transform: uppercase; }
          .offer-caption small { font-size: .625rem; color: var(--faint); }
          .offer-caption strong, .offer-caption small { visibility: hidden; }
          .offer-input:checked + .offer-card .offer-caption { opacity: 1; }
          .offer-input:checked + .offer-card .offer-caption strong, .offer-input:checked + .offer-card .offer-caption small { visibility: visible; }
          .offer-input:checked + .offer-card .offer-caption .micro { color: var(--amber); }
          .draw-actions { display: flex; align-items: center; justify-content: center; gap: 26px; margin-top: 30px; }

          .act, .lamp-act { font: inherit; cursor: pointer; border: 0; background: none; color: var(--amber); font-size: .74rem; font-weight: 700; letter-spacing: .18em; text-transform: uppercase; padding: 12px 4px; text-shadow: 0 0 18px rgba(255,180,94,.45); transition: text-shadow .3s ease, color .3s ease; }
          .act::before { content: "◉ "; }
          .act:hover, .act:focus-visible, .lamp-act:hover, .lamp-act:focus-visible { color: #ffd29b; text-shadow: 0 0 26px rgba(255,180,94,.8); outline: none; }
          .act-link { color: var(--amber); font-size: .7rem; letter-spacing: .16em; text-transform: uppercase; text-decoration: none; margin-left: auto; }
          .act-link:hover, .act-link:focus-visible { text-shadow: 0 0 20px rgba(255,180,94,.7); outline: none; }
          .quiet-link { font-size: .66rem; letter-spacing: .14em; text-transform: uppercase; text-decoration: none; color: var(--faint); }
          .quiet-link:hover { color: var(--cyc-white); }
          .empty { font-size: .75rem; color: var(--soft); }

          /* the reading */
          .reading { padding: 6px 0 10px; }
          .stage { min-height: min(68vh, 700px); }
          .cue-panel { display: none; grid-template-columns: minmax(0, .9fr) minmax(0, 1.1fr); gap: clamp(24px, 4vw, 64px); align-items: start; animation: cue-up .9s var(--ease); }
          @keyframes cue-up { from { opacity: 0; filter: blur(6px); } to { opacity: 1; filter: blur(0); } }
          .proscenium { margin: 0; justify-self: end; width: min(100%, 470px); min-height: 320px; background: var(--cyc-black); outline: 1px solid rgba(232,244,255,.18); outline-offset: 6px; display: grid; place-items: center; overflow: hidden; border-radius: 6px; }
          .proscenium img { width: 100%; height: auto; max-height: 72vh; object-fit: contain; display: block; }
          .proscenium img.reversed { transform: rotate(180deg); }
          .annotation { display: grid; gap: 12px; align-content: start; max-width: 560px; padding-top: 8px; }
          .card-title { margin: 0; font-family: var(--stencil); font-weight: 400; font-size: clamp(1.75rem, 4.4vw, 3rem); line-height: 1.05; letter-spacing: .14em; text-transform: uppercase; text-wrap: balance; }
          .orientation { margin: 0; font-size: .625rem; font-weight: 600; letter-spacing: .14em; text-transform: uppercase; color: var(--rose); }
          .meanings { margin: 0; font-size: .82rem; line-height: 1.6; color: var(--cyc-white); }
          .directive { margin: 8px 0 0; display: grid; gap: 6px; }
          .directive div { display: grid; grid-template-columns: 92px 1fr; gap: 12px; padding: 5px 0; background: linear-gradient(rgba(232,244,255,.12), rgba(232,244,255,.12)) left bottom / 100% 1px no-repeat; }
          .directive dt { font-size: .625rem; font-weight: 600; letter-spacing: .14em; text-transform: uppercase; color: var(--faint); }
          .directive dd { margin: 0; font-size: .72rem; }
          .cue-tracks { margin-top: 10px; display: grid; gap: 8px; }
          .cue-tracks ol { margin: 0; padding: 0; list-style: none; display: grid; gap: 4px; }
          .cue-tracks li { display: flex; align-items: baseline; justify-content: space-between; gap: 12px; font-size: .74rem; }

          .tag { font-size: .58rem; font-weight: 600; letter-spacing: .12em; text-transform: uppercase; color: var(--cobalt-light); white-space: nowrap; }
          .tag.lock { color: var(--rose); }

          .cue-rail { position: relative; display: flex; justify-content: space-between; gap: 12px; margin: 30px 0 34px; padding-top: 22px; }
          .rail-line { position: absolute; left: 0; right: 0; top: 6px; height: 1px; background: linear-gradient(90deg, transparent, rgba(138,155,224,.6) 8%, rgba(138,155,224,.6) 92%, transparent); }
          .cue-tick { position: relative; flex: 1; display: grid; gap: 3px; cursor: pointer; color: var(--faint); transition: color .3s ease; }
          .cue-tick:hover { color: var(--soft); }
          .tick-dot { position: absolute; top: -21px; left: 0; width: 11px; height: 11px; border-radius: 50%; background: var(--cobalt); transition: background .3s ease, box-shadow .4s ease; }
          .tick-num { font-family: var(--stencil); font-size: .75rem; letter-spacing: .2em; text-transform: uppercase; }
          .tick-phase { font-size: .625rem; letter-spacing: .12em; text-transform: uppercase; }
          .tick-card { font-size: .6875rem; }

          .generate { display: flex; align-items: center; justify-content: center; flex-wrap: wrap; gap: 14px 28px; padding: 18px 0 8px; }
          .ratings-toggle { display: flex; align-items: center; gap: 10px; cursor: pointer; font-size: .72rem; }
          .ratings-toggle input { accent-color: var(--amber); width: 15px; height: 15px; margin: 0; }
          .ratings-toggle small { color: var(--faint); font-size: .625rem; }

          .running-order { padding: 14px 0 4px; }
          .ro-list { margin: 0; padding: 0; list-style: none; columns: 2 420px; column-gap: 56px; }
          .ro-cue { break-after: avoid; padding: 16px 0 6px; font-family: var(--stencil); font-size: .72rem; letter-spacing: .2em; text-transform: uppercase; color: var(--cobalt-light); }
          .ro-track { break-inside: avoid; display: grid; grid-template-columns: 28px minmax(0, 1fr) auto auto; gap: 12px; align-items: baseline; padding: 6px 0; font-size: .74rem; }
          .ro-n, .ro-meta { color: var(--faint); font-size: .6875rem; }
          .ro-title { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }

          .deal { padding: 26px 0 8px; }
          .houselights { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: clamp(16px, 3vw, 40px); }
          .houselight { display: grid; justify-items: center; text-align: center; gap: 8px; }
          .lamp { width: 64px; height: 64px; border-radius: 50%; background: radial-gradient(circle at 50% 45%, rgba(232,244,255,.55), rgba(138,155,224,.18) 55%, transparent 72%); transition: background .5s ease, transform .5s var(--ease); }
          .houselight:hover .lamp, .houselight:focus-within .lamp { background: radial-gradient(circle at 50% 45%, #ffe2bd, rgba(255,180,94,.5) 46%, transparent 72%); transform: scale(1.06); }
          .houselight.empty .lamp { background: radial-gradient(circle, rgba(42,58,111,.5), transparent 70%); }
          .houselight .role { color: var(--soft); }
          .houselight strong { font-size: .78rem; font-weight: 600; max-width: 26ch; overflow-wrap: anywhere; }
          .houselight small { font-size: .625rem; color: var(--faint); max-width: 30ch; line-height: 1.5; }
          .houselight form { margin: 0; }
          .lamp-act { font-size: .64rem; padding: 6px 2px; }

          .floor { display: flex; flex-wrap: wrap; align-items: baseline; gap: 8px 22px; margin-top: 34px; padding-top: 14px; font-size: .6875rem; color: var(--faint); background: linear-gradient(90deg, rgba(232,244,255,.16), transparent 70%) left top / 100% 1px no-repeat; }
          .floor span { margin-right: auto; }
          .floor a { text-decoration: none; letter-spacing: .12em; text-transform: uppercase; font-size: .625rem; }
          .floor a:hover { color: var(--cyc-white); }

          @media (max-width: 980px) {
            .deck-line { grid-template-columns: 1fr; gap: 14px; }
            .day-state { justify-content: flex-start; }
            .offer-row { grid-template-columns: repeat(2, minmax(0, 1fr)); }
            .cue-panel { grid-template-columns: 1fr; }
            .proscenium { justify-self: center; width: min(100%, 420px); }
            .houselights { grid-template-columns: repeat(2, minmax(0, 1fr)); row-gap: 30px; }
          }
          @media (max-width: 620px) {
            .tarot-page { width: calc(100% - 24px); }
            .cue-rail { overflow-x: auto; justify-content: flex-start; }
            .cue-tick { min-width: 120px; }
            .ro-track { grid-template-columns: 24px minmax(0, 1fr) auto; }
            .ro-meta { display: none; }
          }
          @media (prefers-reduced-motion: reduce) {
            .light, .flipper, .lamp, .deck-link { transition: none; }
            .cue-panel { animation: none; }
          }
        CSS
      end
    end
  end
end
