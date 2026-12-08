# frozen_string_literal: true

module Triptych
  module Views
    # Macrocosm reuses the Almanac instrument skin and playlist machinery, but
    # re-centers the timewave on a birth date and reads lightweight natal symbols.
    class MacrocosmPlayer < AlmanacPlayer
      def initialize(birth_date:, **kwargs)
        @birth_date = birth_date&.to_date
        super(**kwargs)
      end

      def view_template
        doctype
        html(lang: "en") do
          head do
            title { "Macrocosm" }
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
            div(class: "almanac-page macrocosm-page") do
              render_nav
              if @birth_date
                render_masthead
                render_flash
                render_instrument
                render_resonance
                render_sequence
              else
                render_birthdate_gate
                render_flash
              end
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
            a(href: "/trip/macro", class: "active") { "Macrocosm" }
            a(href: "/trip/hexagram") { "Hexagram" }
          end
        end
      end

      def render_birthdate_gate
        header(class: "masthead") do
          div do
            div(class: "kicker") { "Personal cosmological player" }
            h1 { "Macrocosm" }
            p(class: "lede") do
              "Choose a birth date to establish the personal zero of the timewave. Macrocosm uses lightweight symbolic natal correspondences—sun sign, season, hexagram, and personal wave phase—not a full birth-chart calculation."
            end
          end
          form(action: "/trip/macro", method: "get", class: "date-console") do
            label(for: "birth_date") { "Birth date" }
            div(class: "date-row") do
              input(type: "date", id: "birth_date", name: "birth_date", required: true)
              input(type: "hidden", name: "date", value: @date.iso8601)
              button(type: "submit") { "Cast zero" }
            end
          end
        end
      end

      def render_masthead
        natal = reading[:natal].to_h
        header(class: "masthead") do
          div do
            div(class: "kicker") { "Personal cosmological player" }
            h1 { "Macrocosm" }
            p(class: "lede") do
              "A birth date becomes the personal zero of the timewave. The selected day is then read as a transit through that natal wave—symbolic astrology, not a full birth-chart calculation."
            end
            p(class: "lede") do
              "#{natal[:sun_sign]} sun · #{natal[:element]} / #{natal[:modality]} · #{natal[:chinese_zodiac]} year · personal wave day #{natal[:personal_wave_day]} · phase #{natal[:personal_wave_phase]}"
            end
          end
          form(action: "/trip/macro", method: "get", class: "date-console") do
            label(for: "birth_date") { "Birth date" }
            div(class: "date-row") do
              input(type: "date", id: "birth_date", name: "birth_date", value: @birth_date.iso8601, required: true)
            end
            label(for: "date") { "Transit date" }
            div(class: "date-row") do
              input(type: "date", id: "date", name: "date", value: @date.iso8601)
              button(type: "submit") { "Retune" }
            end
            div(class: "date-steps") do
              a(href: macro_url(@date - 7)) { "−7d" }
              a(href: macro_url(@date - 1)) { "−1d" }
              a(href: macro_url(Date.current), class: ("today" unless @date == Date.current)) { "today" }
              a(href: macro_url(@date + 1)) { "+1d" }
              a(href: macro_url(@date + 7)) { "+7d" }
            end
          end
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
            else
              span(class: "panel-label") { "Generation" }
              h2 { "Tune the natal current" }
              p { "The sequence is deterministic for this birth date, transit date, and catalog state. Materializing it creates a normal radio playlist." }
              form(action: "/trip/macro/lane", method: "post", data: { turbo: "false" }) do
                input(type: "hidden", name: "authenticity_token", value: @token)
                input(type: "hidden", name: "date", value: @date.iso8601)
                input(type: "hidden", name: "birth_date", value: @birth_date.iso8601)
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

      def render_reading_panel
        natal = reading[:natal].to_h
        natal_hex = natal[:day_hexagram].to_h
        section(class: "plate-section reading-panel") do
          span(class: "panel-label") { "Natal reading" }
          dl(class: "reading-list") do
            reading_row("Natal sun", "#{natal[:sun_sign]} · #{natal[:element]} / #{natal[:modality]}")
            reading_row("Natal season", natal[:season].to_s)
            reading_row("Birth hexagram", "##{natal_hex[:seq]} #{natal_hex[:name]}")
            reading_row("Personal novelty", novelty_hexagram_label)
          end
        end
      end

      def render_generated_card; end

      def macro_url(date)
        "/trip/macro?date=#{date.to_date.iso8601}&birth_date=#{@birth_date.iso8601}"
      end

      alias almanac_url macro_url
    end
  end
end
