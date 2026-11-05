module Triptych
  module Views
    class Readings < Phlex::HTML
      def initialize(readings:)
        @readings = readings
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
        title { "Triptych — Song Readings" }
        meta(name: "viewport", content: "width=device-width, initial-scale=1")
        link(rel: "preconnect", href: "https://fonts.googleapis.com")
        link(rel: "preconnect", href: "https://fonts.gstatic.com", crossorigin: true)
        link(rel: "stylesheet", href: "https://fonts.googleapis.com/css2?family=Saira+Stencil+One&family=IBM+Plex+Mono:wght@400;500;600&display=swap")
        style { raw(Phlex::SGML::SafeValue.new(css)) }
      end

      def render_body
        header(class: "topbar") do
          h1 { "Triptych — Song Readings" }
          nav do
            a(href: "/trip/catalog") { "Catalog" }
            a(href: "/trip/albums") { "Albums" }
            a(href: "/trip/ops/takes") { "Takes" }
            a(href: "/trip/readings", class: "active") { "Readings" }
          end
        end

        if @readings.empty?
          p(class: "empty") { "No readings yet — import with: bin/rails runner scripts/import_song_readings.rb (from the VAMP root)" }
          return
        end

        div(class: "intro") do
          plain "A tarot reading for each song on the album — cards in narrative order,"
          plain " reversals marked, hexagram as the song's stance. Curated, not drawn."
        end

        @readings.each { |reading| reading_section(reading) }

        footer(class: "foot") { "#{@readings.size} readings" }
      end

      def reading_section(reading)
        article(class: "reading") do
          header(class: "reading-head") do
            span(class: "pos") { reading.position.to_s }
            h2 { reading.title }
            if reading.work
              a(href: "/trip/ops/takes?work_id=#{reading.work_id}", class: "work-link") { reading.work.title }
            else
              span(class: "work-missing", title: "no matching work in the catalog yet") { "unlinked" }
            end
          end

          div(class: "hexagram") do
            span(class: "hex-num") { "Hexagram #{reading.hexagram_number}" }
            span(class: "hex-name") { reading.hexagram_name }
          end

          div(class: "cards") do
            reading.card_images.each do |card|
              figure(class: card[:reversed] ? "card rev" : "card") do
                img(src: card_src(card), alt: card[:name] + (card[:reversed] ? " reversed" : ""))
                figcaption { card[:name] }
              end
            end
          end

          p(class: "prose") { reading.prose }
        end
      end

      def card_src(card)
        view_context.image_path("#{card[:dir]}/#{card[:file]}")
      end

      def css
        <<~CSS
          * { margin: 0; padding: 0; box-sizing: border-box; }
          body { font-family: 'IBM Plex Mono', ui-monospace, monospace; background: #04040a; color: #e8f4ff; font-size: 0.6875rem; line-height: 1.5; }
          .topbar { display: flex; align-items: center; gap: 16px; padding: 12px 24px; }
          .topbar h1 { font-family: 'Saira Stencil One', Impact, sans-serif; font-size: 0.75rem; letter-spacing: 0.24em; text-transform: uppercase; }
          .topbar nav { margin-left: auto; }
          .topbar nav a { color: #3d5290; text-decoration: none; margin-left: 12px; font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; }
          .topbar nav a:hover, .topbar nav a.active { color: #ffb45e; }
          .intro { padding: 8px 24px 16px; color: rgba(232,244,255,0.4); font-size: 0.625rem; }
          .empty { padding: 24px; color: rgba(232,244,255,0.4); }
          .reading { padding: 24px; border-top: 1px solid rgba(232,244,255,0.08); }
          .reading-head { display: flex; align-items: baseline; gap: 12px; flex-wrap: wrap; }
          .pos { font-family: 'Saira Stencil One', Impact, sans-serif; color: rgba(232,244,255,0.25); font-size: 0.875rem; letter-spacing: 0.14em; }
          .reading-head h2 { font-family: 'Saira Stencil One', Impact, sans-serif; font-size: 0.875rem; letter-spacing: 0.14em; text-transform: uppercase; color: #e8f4ff; }
          .work-link { color: #3d5290; text-decoration: none; font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; }
          .work-link:hover { color: #ffb45e; }
          .work-missing { color: rgba(232,244,255,0.18); font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; }
          .hexagram { margin-top: 6px; display: flex; gap: 10px; align-items: baseline; }
          .hex-num { color: #ffb45e; font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; }
          .hex-name { color: rgba(232,244,255,0.55); font-size: 0.625rem; font-style: italic; }
          .cards { display: flex; flex-wrap: wrap; gap: 10px; margin-top: 14px; }
          .card { width: 96px; }
          .card img { width: 96px; display: block; border: 1px solid rgba(232,244,255,0.12); opacity: 0.9; }
          .card.rev img { border-color: rgba(224,138,165,0.35); }
          .card figcaption { font-size: 0.5625rem; color: rgba(232,244,255,0.4); margin-top: 4px; line-height: 1.4; }
          .card.rev figcaption { color: #e08aa5; }
          .prose { margin-top: 14px; max-width: 60rem; color: rgba(232,244,255,0.65); line-height: 1.7; }
          .foot { padding: 16px 24px 32px; font-size: 0.625rem; color: rgba(232,244,255,0.3); }
        CSS
      end
    end
  end
end
