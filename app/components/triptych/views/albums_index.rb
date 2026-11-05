module Triptych
  module Views
    # The record shelf (spec §5.6 / Phase 4): live albums with variant chips
    # and play/edit/archive actions. Night Cyclorama tokens are copied at
    # view level — no shared-file edits.
    class AlbumsIndex < Phlex::HTML
      def initialize(albums:, token:, notice: nil, alert: nil)
        @albums = albums
        @token = token
        @notice = notice
        @alert = alert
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
        title { "Triptych — Albums" }
        meta(name: "viewport", content: "width=device-width, initial-scale=1")
        link(rel: "preconnect", href: "https://fonts.googleapis.com")
        link(rel: "preconnect", href: "https://fonts.gstatic.com", crossorigin: true)
        link(rel: "stylesheet", href: "https://fonts.googleapis.com/css2?family=Saira+Stencil+One&family=IBM+Plex+Mono:wght@400;500;600&display=swap")
        style { raw(Phlex::SGML::SafeValue.new(css)) }
      end

      def render_body
        div(class: "shelf-page") do
          header(class: "topbar") do
            h1 { "Triptych — Albums" }
            nav do
              a(href: "/trip/catalog") { "Catalog" }
              a(href: "/trip/readings") { "Readings" }
              a(href: "/trip/ops/takes") { "Takes" }
              a(href: "/trip/albums/new", class: "nav-new") { "+ New Album" }
            end
          end

          flash_line

          if @albums.empty?
            div(class: "empty") do
              p { "No albums on the shelf yet." }
              p(class: "hint") do
                raw(Phlex::SGML::SafeValue.new(
                  "Make one → <a href=\"/trip/albums/new\">+ New Album</a>, or seed the demo: " \
                  "<code>bin/rails runner scripts/seed_demo_album.rb</code>"
                ))
              end
            end
          else
            div(class: "shelf") do
              @albums.each { |album| render_album(album) }
            end
          end
        end
      end

      def render_album(album)
        article(class: "album-card") do
          div(class: "card-head") do
            h2 { album.title }
            span(class: "card-meta") { "#{album.tracks.count} tracks · #{album.variants.count} variants" }
          end
          div(class: "variant-chips") do
            album.variants_ordered.each do |variant|
              span(class: "chip") { "#{variant.key} · #{variant.name}" }
            end
          end
          div(class: "card-actions") do
            a(href: "/trip/albums/#{album.id}", class: "btn primary") { "▶ Play" }
            a(href: "/trip/albums/#{album.id}/edit", class: "btn") { "Edit" }
            form(method: "post", action: "/trip/albums/#{album.id}/archive", class: "inline-form") do
              input(type: "hidden", name: "_method", value: "patch")
              input(type: "hidden", name: "authenticity_token", value: @token)
              button(type: "submit", class: "btn danger") { "Archive" }
            end
          end
        end
      end

      def flash_line
        div(class: "flash notice") { @notice } if @notice
        div(class: "flash alert") { @alert } if @alert
      end

      def css
        <<~CSS
          :root {
            --cyc-black: #04040a;
            --cyc-black-2: #060714;
            --cobalt-deep: #101a3c;
            --cobalt: #2a3a6f;
            --cobalt-light: #3d5290;
            --rose-deep: #33204a;
            --rose: #5b2c46;
            --rose-light: #e08aa5;
            --amber: #ffb45e;
            --amber-dim: #8a6233;
            --cyc-white: #e8f4ff;
            --cyc-white-dim: rgba(232, 244, 255, 0.42);
            --cyc-night: linear-gradient(to top, #04040a 0%, #060714 100%);
            --font-display: 'Saira Stencil One', Impact, sans-serif;
            --font-mono: 'IBM Plex Mono', ui-monospace, 'SF Mono', monospace;
            --text-display: clamp(1.75rem, 5vw, 2.125rem);
            --text-cue: 0.75rem;
            --text-data: 0.6875rem;
            --text-micro: 0.625rem;
            --cyc-space-xs: 4px;
            --cyc-space-sm: 8px;
            --cyc-space-md: 16px;
            --cyc-space-lg: 24px;
            --cyc-space-xl: 40px;
            --cyc-ease: cubic-bezier(0.4, 0, 0.2, 1);
            --cyc-duration: 600ms;
            --cyc-duration-fast: 200ms;
          }
          * { margin: 0; padding: 0; box-sizing: border-box; }
          body { font-family: var(--font-mono); background: var(--cyc-night); color: var(--cyc-white); font-size: var(--text-data); line-height: 1.5; min-height: 100vh; }
          .shelf-page { min-height: 100vh; padding: var(--cyc-space-xl); max-width: 760px; margin: 0 auto; }

          .topbar { display: flex; justify-content: space-between; align-items: baseline; gap: var(--cyc-space-lg); padding-bottom: var(--cyc-space-lg); border-bottom: 1px solid var(--cyc-white-dim); margin-bottom: var(--cyc-space-xl); }
          h1 { font-family: var(--font-display); font-size: var(--text-display); letter-spacing: 0.14em; text-transform: uppercase; color: var(--cyc-white); }
          nav { display: flex; gap: var(--cyc-space-md); }
          nav a { color: var(--cyc-white-dim); text-decoration: none; font-size: var(--text-cue); text-transform: uppercase; letter-spacing: 0.12em; transition: color var(--cyc-duration-fast) var(--cyc-ease); }
          nav a:hover, nav a.nav-new { color: var(--amber); }

          .flash { padding: var(--cyc-space-sm) var(--cyc-space-md); margin-bottom: var(--cyc-space-md); font-size: var(--text-cue); border: 1px solid; }
          .flash.notice { color: var(--cyc-white); border-color: var(--cobalt-light); background: var(--cobalt-deep); }
          .flash.alert { color: var(--rose-light); border-color: var(--rose); background: var(--rose-deep); }

          .shelf { display: flex; flex-direction: column; gap: var(--cyc-space-md); }
          .album-card { border: 1px solid var(--cyc-white-dim); padding: var(--cyc-space-md) var(--cyc-space-lg); display: flex; flex-direction: column; gap: var(--cyc-space-sm); background: rgba(232, 244, 255, 0.03); }
          .card-head { display: flex; justify-content: space-between; align-items: baseline; gap: var(--cyc-space-md); }
          h2 { font-family: var(--font-display); font-size: 1.25rem; letter-spacing: 0.12em; text-transform: uppercase; color: var(--cyc-white); }
          .card-meta { color: var(--cyc-white-dim); font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.1em; }
          .variant-chips { display: flex; flex-wrap: wrap; gap: var(--cyc-space-sm); }
          .chip { font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.1em; color: var(--cyc-white-dim); border: 1px solid var(--cyc-white-dim); padding: 2px var(--cyc-space-sm); }
          .card-actions { display: flex; align-items: center; gap: var(--cyc-space-sm); margin-top: var(--cyc-space-xs); }
          .inline-form { display: inline; }
          .btn { font-family: var(--font-mono); font-size: var(--text-micro); text-transform: uppercase; letter-spacing: 0.12em; background: transparent; color: var(--cyc-white-dim); border: 1px solid var(--cyc-white-dim); padding: var(--cyc-space-xs) var(--cyc-space-sm); cursor: pointer; text-decoration: none; transition: all var(--cyc-duration-fast) var(--cyc-ease); }
          .btn:hover { color: var(--cyc-white); border-color: var(--cyc-white); }
          .btn.primary { color: var(--amber); border-color: var(--amber-dim); }
          .btn.primary:hover { border-color: var(--amber); }
          .btn.danger:hover { color: var(--rose-light); border-color: var(--rose-light); }

          .empty { border: 1px solid var(--cyc-white-dim); padding: var(--cyc-space-xl); text-align: center; color: var(--cyc-white-dim); }
          .empty p { margin-bottom: var(--cyc-space-sm); }
          .hint a { color: var(--amber); }
          .hint code { color: var(--rose-light); }
        CSS
      end
    end
  end
end
