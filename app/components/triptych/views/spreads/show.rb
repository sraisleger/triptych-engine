module Triptych
  module Views
    module Spreads
      class Show < Triptych::ApplicationComponent
        def initialize(spread:, dealer:)
          @spread = spread
          @dealer = dealer
        end

        def view_template
          doctype
          html do
            head { render_head }
            body do
              render_nav
              if @spread
                render_spread
              else
                render_draw_ritual
              end
            end
          end
        end

        def render_nav
          nav(class: "cyc-topnav") do
            span(class: "cyc-topnav-brand") { "TRIPTYCH" }
            div(class: "cyc-topnav-links") do
              a(href: "/trip/catalog") { "Catalog" }
              a(href: "/trip/albums") { "Albums" }
              a(href: "/trip/readings") { "Readings" }
              a(href: "/trip/almanac") { "Almanac" }
              a(href: "/trip/hexagram") { "Hexagram" }
              a(href: "/trip/radio") { "Wireless" }
              a(href: "/trip/ops/takes") { "Takes" }
              a(href: "/trip/lab") { "Lab" }
            end
          end
        end

        def render_head
          title { @spread ? "Triptych — Today's Spread" : "Triptych — Draw Your Spread" }
          meta(name: "viewport", content: "width=device-width, initial-scale=1")
          csrf_meta_tags
          csp_meta_tag
          link(rel: "preconnect", href: "https://fonts.googleapis.com")
          link(rel: "preconnect", href: "https://fonts.gstatic.com", crossorigin: true)
          link(rel: "stylesheet", href: "https://fonts.googleapis.com/css2?family=Saira+Stencil+One&family=IBM+Plex+Mono:wght@400;500;600&display=swap")
          style { raw(Phlex::SGML::SafeValue.new(cyc_styles)) }
          javascript_importmap_tags
        end

        private

        def render_spread
          article(class: "triptych phase-opening") do
            div(class: "cyc-content") do
              render_header
              render_phase_cards
              render_pool_summary
              render_start_listening
            end
          end
        end

        def render_header
          header(class: "cyc-spread-header") do
            h1(class: "cyc-title") { "Today's Spread" }
            time(datetime: @spread.drawn_at.iso8601, class: "cyc-meta") do
              @spread.drawn_at.strftime("%b %d, %H:%M")
            end
            p(class: "cyc-meta") do
              plain "Alignment: "
              span() { @spread.alignment }
              plain " · Template: "
              span() { @spread.template_name }
            end
          end
        end

        def render_phase_cards
          div(class: "cyc-cards-list") do
            @spread.phase_cards.each do |card|
              render Triptych::Views::Spreads::CardPlate.new(card: card)
            end
          end
        end

        def render_pool_summary
          return unless @spread.pool_query.present?
          div(class: "cyc-pool-summary") do
            h2(class: "cyc-section-label") { "Pool Constraints" }
            dl(class: "cyc-constraint-grid") do
              render_constraint("Vocal Required", @spread.pool_query["require_vocal"])
              render_constraint("Arrangement", @spread.pool_query["arrangement_bias"])
              render_constraint("Grades", Array(@spread.pool_query["allow_grades"]).join(", "))
              render_constraint("Sections", Array(@spread.pool_query["section_kinds"]).join(", "))
            end
          end
        end

        def render_constraint(label, value)
          return unless value.present? && value != false
          div(class: "cyc-constraint") { dt(class: "cyc-constraint-label") { label }; dd(class: "cyc-constraint-value") { value.to_s } }
        end

        def render_start_listening
          div(class: "cyc-start-listening") do
            form(
              action: Triptych::Engine.routes.url_helpers.sessions_path,
              method: "post",
              data: { turbo: "false" },
              class: "cyc-start-form"
            ) do
              input(type: "hidden", name: "authenticity_token", value: csrf_token)
              input(type: "hidden", name: "spread_id", value: @spread.id.to_s)
              button(type: "submit", class: "cyc-start-btn") { "Begin Listening" }
            end
          end
        end

        def csrf_token
          view_context.send(:form_authenticity_token)
        end

        def cyc_styles
          <<~CSS
            * { margin: 0; padding: 0; box-sizing: border-box; }
            .cyc-topnav {
              position: fixed;
              top: 0; left: 0; right: 0;
              display: flex;
              justify-content: space-between;
              align-items: center;
              padding: 0.75rem 1.5rem;
              background: rgba(4, 4, 10, 0.85);
              z-index: 10;
            }
            .cyc-topnav-brand {
              font-family: var(--font-display, 'Saira Stencil One', Impact, sans-serif);
              font-size: 0.625rem;
              letter-spacing: 0.24em;
              color: var(--cyc-white-dim, rgba(232, 244, 255, 0.42));
            }
            .cyc-topnav-links { display: flex; gap: 1.25rem; }
            .cyc-topnav-links a {
              color: var(--cobalt-light, #3d5290);
              text-decoration: none;
              font-size: 0.625rem;
              text-transform: uppercase;
              letter-spacing: 0.14em;
            }
            .cyc-topnav-links a:hover { color: var(--amber, #ffb45e); }
            body {
              font-family: 'IBM Plex Mono', ui-monospace, monospace;
              background: linear-gradient(to top, #04040a 0%, #060714 100%);
              color: #e8f4ff;
              font-size: 0.6875rem;
              line-height: 1.5;
              min-height: 100vh;
              -webkit-font-smoothing: antialiased;
            }
            .triptych {
              --cyc-black: #04040a;
              --cobalt-light: #3d5290;
              --rose-light: #e08aa5;
              --amber: #ffb45e;
              --cyc-white: #e8f4ff;
              --cyc-white-dim: rgba(232, 244, 255, 0.42);
              --font-display: 'Saira Stencil One', Impact, sans-serif;
              --font-mono: 'IBM Plex Mono', ui-monospace, monospace;
              min-height: 100vh;
              display: flex;
              flex-direction: column;
              align-items: center;
              justify-content: center;
              padding: 2.5rem 1.5rem;
            }
            .triptych h1 { font-family: var(--font-display); letter-spacing: 0.24em; text-transform: uppercase; }
            .cyc-content {
              width: 100%;
              max-width: 36rem;
            }
            .cyc-content--centered {
              max-width: 32rem;
              text-align: center;
            }
            .cyc-title {
              font-family: var(--font-display);
              font-size: clamp(1.75rem, 5vw, 2.125rem);
              letter-spacing: 0.24em;
              text-transform: uppercase;
              margin-bottom: 1rem;
            }
            .cyc-lede {
              font-size: 0.75rem;
              color: var(--cyc-white-dim);
              line-height: 1.6;
              margin-bottom: 2.5rem;
            }
            .cyc-cards-grid {
              display: grid;
              grid-template-columns: repeat(4, 1fr);
              gap: 1rem;
              max-width: 32rem;
              margin: 0 auto;
            }
            .cyc-status-area {
              margin-top: 2rem;
              min-height: 1.5rem;
            }
            .cyc-hint {
              font-size: 0.625rem;
              text-transform: uppercase;
              letter-spacing: 0.14em;
              color: var(--cyc-white-dim);
            }
            .cyc-spread-header { margin-bottom: 2rem; }
            .cyc-meta {
              font-size: 0.625rem;
              color: var(--cyc-white-dim);
              font-variant-numeric: tabular-nums;
              margin-top: 0.25rem;
            }
            .cyc-cards-list { display: flex; flex-direction: column; gap: 1rem; }
            .cyc-pool-summary { margin-top: 2.5rem; padding-top: 1.5rem; }
            .cyc-section-label {
              font-size: 0.625rem;
              text-transform: uppercase;
              letter-spacing: 0.14em;
              color: var(--cyc-white-dim);
              margin-bottom: 0.75rem;
            }
            .cyc-constraint-grid {
              display: grid;
              grid-template-columns: 1fr 1fr;
              gap: 0.5rem 1.5rem;
            }
            .cyc-constraint { display: flex; justify-content: space-between; }
            .cyc-constraint-label {
              font-size: 0.625rem;
              text-transform: uppercase;
              letter-spacing: 0.1em;
              color: var(--cyc-white-dim);
            }
            .cyc-constraint-value { font-variant-numeric: tabular-nums; }
            .cyc-start-listening {
              margin-top: 2.5rem;
              display: flex;
              justify-content: center;
            }
            .cyc-start-form { display: inline; }
            .cyc-start-btn {
              font-family: var(--font-display);
              font-size: 0.75rem;
              letter-spacing: 0.24em;
              text-transform: uppercase;
              color: var(--amber);
              background: transparent;
              border: 1px solid rgba(255, 180, 94, 0.3);
              padding: 0.75rem 2rem;
              cursor: pointer;
              transition: all 0.2s ease;
            }
            .cyc-start-btn:hover {
              border-color: var(--amber);
              background: rgba(255, 180, 94, 0.08);
            }
            .text-cobalt-light { color: var(--cobalt-light) !important; }
            .text-rose-light { color: var(--rose-light) !important; }
            .text-cyc-white { color: var(--cyc-white) !important; }
            .triptych-card-plate {
              background: transparent; border: none; border-radius: 0;
              padding: 1.25rem; position: relative;
            }
            .triptych-card-plate::before {
              content: ''; position: absolute; inset: 0;
              background: radial-gradient(ellipse at center, rgba(42, 58, 111, 0.15), transparent 70%);
              pointer-events: none;
            }
            .triptych-facedown {
              aspect-ratio: 1; width: 100%; max-width: 120px;
              border: none; border-radius: 50%;
              background: radial-gradient(circle at center, rgba(16, 26, 60, 0.6), rgba(4, 4, 10, 0.3));
              cursor: pointer; transition: background 0.2s ease; position: relative;
              margin: 0 auto;
            }
            .triptych-facedown:hover {
              background: radial-gradient(circle at center, rgba(42, 58, 111, 0.8), rgba(4, 4, 10, 0.4));
            }
            .triptych-facedown.selected {
              background: radial-gradient(circle at center, rgba(255, 180, 94, 0.3), rgba(16, 26, 60, 0.5));
            }
            .triptych-facedown.dimmed {
              opacity: 0.2;
            }
            .cyc-status { color: var(--amber); font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; }
            .cyc-error { color: #8a6233; font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; }
            .cyc-facedown-mark {
              position: absolute; inset: 0;
              display: flex; align-items: center; justify-content: center;
              color: rgba(232, 244, 255, 0.06);
              font-size: 1.25rem;
            }
            .cyc-resolution { color: var(--cyc-white-dim); }
            .cyc-card-head {
              display: flex; align-items: flex-start; justify-content: space-between;
              margin-bottom: 0.75rem;
            }
            .cyc-card-title-group {
              display: flex; align-items: baseline; gap: 0.75rem;
            }
            .cyc-roman {
              font-size: 0.625rem; font-variant-numeric: tabular-nums;
              color: var(--cyc-white-dim);
            }
            .cyc-card-name {
              font-size: 0.75rem; font-weight: 500; letter-spacing: 0.01em;
            }
            .cyc-card-meta {
              display: flex; align-items: center; gap: 0.5rem;
              font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em;
            }
            .cyc-reversed { color: var(--cyc-white-dim); font-style: italic; }
            .cyc-card-body { margin-top: 0.5rem; padding-top: 0.5rem; }
            .cyc-card-meaning {
              font-size: 0.625rem; line-height: 1.6; color: var(--cyc-white-dim);
            }
            .cyc-card-meaning--reversed { font-style: italic; }
            .cyc-axis-tags {
              display: flex; flex-wrap: wrap; gap: 0.5rem; margin-top: 0.75rem;
            }
            .cyc-axis-tag {
              font-size: 0.5625rem; color: var(--cyc-white-dim);
            }
            @media (prefers-reduced-motion: reduce) {
              .triptych-facedown { transition: none; }
            }
          CSS
        end

        def offer_url
          Triptych::Engine.routes.url_helpers.offer_spread_path(format: :json)
        end

        def draw_url
          Triptych::Engine.routes.url_helpers.draw_spread_path
        end

        def render_draw_ritual
          article(class: "triptych phase-opening",
                  data: {
                    controller: "triptych--spread",
                    triptych__spread_offer_url_value: offer_url,
                    triptych__spread_draw_url_value: draw_url
                  }) do
            div(class: "cyc-content cyc-content--centered") do
              h1(class: "cyc-title") { "Draw Your Spread" }
              p(class: "cyc-lede") do
                plain "Four Major Arcana are offered. Choose one — the anchor card. "
                plain "Everything else is dealt. The spread shapes today's listening."
              end

              div(class: "cyc-cards-grid",
                  data: { triptych__spread_target: "cards" }) do
                4.times do |i|
                  render Triptych::Views::Spreads::FacedownCard.new(position: i)
                end
              end

              div(class: "cyc-status-area",
                  data: { triptych__spread_target: "status" }) do
                span(class: "cyc-hint") { "Select a card to begin" }
              end
            end
          end
        end
      end
    end
  end
end
