module Triptych
  module Ops
    class SeamsShow < Phlex::HTML
      def initialize(seam:)
        @seam = seam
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
        title { "Triptych Ops — Seam ##{@seam.id}" }
        meta(name: "viewport", content: "width=device-width, initial-scale=1")
        link(rel: "preconnect", href: "https://fonts.googleapis.com")
        link(rel: "preconnect", href: "https://fonts.gstatic.com", crossorigin: true)
        link(rel: "stylesheet", href: "https://fonts.googleapis.com/css2?family=Saira+Stencil+One&family=IBM+Plex+Mono:wght@400;500;600&display=swap")
        style { raw(Phlex::SGML::SafeValue.new(css)) }
      end

      def render_body
        div(class: "container") do
          a(href: "/trip/ops/seams", class: "back") { "← Back to seams" }

          h1 { "Seam ##{@seam.id}" }

          div(class: "grade-badge grade-#{@seam.grade}") { @seam.grade.upcase }

          div(class: "detail-grid") do
            render_detail("Score", @seam.effective_score&.round(4).to_s)
            render_detail("Relation", @seam.relation)
            render_detail("Bridge Strategy", @seam.bridge_strategy)
            render_detail("Quantize", @seam.quantize)
            render_detail("Offset", "#{@seam.offset_ms}ms")
            render_detail("Correlation", @seam.correlation&.round(4).to_s || "ambiguous")
            render_detail("Tempo Ratio", "#{@seam.tempo_ratio&.round(4)} (#{((@seam.tempo_ratio - 1) * 100).round(1)}%)")
            render_detail("Energy Delta", @seam.energy_delta&.round(4).to_s)
            render_detail("Crossfade", "#{@seam.crossfade_ms}ms")
            render_detail("Plays", @seam.plays.to_s)
            render_detail("Rating", @seam.rating&.round(4).to_s || "—")
          end

          h2 { "From Section" }
          render_section_info(@seam.from_section)

          h2 { "To Section" }
          render_section_info(@seam.to_section)

          div(class: "actions") do
            if @seam.bridge_path && File.exist?(@seam.bridge_path)
              span(class: "badge ok") { "Bridge rendered" }
              a(href: "#", class: "btn") { "Play bridge" }
            else
              span(class: "badge pending") { "Bridge not rendered" }
              form(action: "/trip/ops/seams/#{@seam.id}/render", method: "post", style: "display:inline") do
                button(type: "submit", class: "btn") { "Render bridge" }
              end
            end
          end
        end
      end

      def render_detail(label, value)
        div(class: "detail") do
          span(class: "detail-label") { label }
          span(class: "detail-value") { value }
        end
      end

      def render_section_info(section)
        take = section.take
        div(class: "section-info") do
          div(class: "si-title") { take.work&.title || "Unknown" }
          div(class: "si-meta") do
            span { section.kind }
            span(class: "dot") { "·" }
            span { "pos #{section.position}" }
            span(class: "dot") { "·" }
            span { "#{section.start_time.round(1)}s → #{section.end_time.round(1)}s" }
            span(class: "dot") { "·" }
            span { "energy: #{section.energy&.round(3)}" }
            span(class: "dot") { "·" }
            span { "confidence: #{section.confidence&.round(3)}" }
            span(class: "dot") { "·" }
            span { "#{take.bpm&.round(1)} BPM" }
          end
        end
      end

      def css
        <<~CSS
          * { margin: 0; padding: 0; box-sizing: border-box; }
          body { font-family: 'IBM Plex Mono', ui-monospace, monospace; background: #04040a; color: #e8f4ff; font-size: 0.6875rem; line-height: 1.5; }
          .container { max-width: 800px; margin: 0 auto; padding: 24px; }
          .back { color: #3d5290; text-decoration: none; font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; display: block; margin-bottom: 16px; }
          .back:hover { color: #ffb45e; }
          h1 { font-family: 'Saira Stencil One', Impact, sans-serif; font-size: clamp(1.75rem, 5vw, 2.125rem); letter-spacing: 0.24em; text-transform: uppercase; margin-bottom: 8px; }
          h2 { font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; margin: 20px 0 8px; color: rgba(232,244,255,0.12); }
          .grade-badge { display: inline-block; padding: 4px 12px; font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; font-weight: 600; margin-bottom: 20px; }
          .grade-excellent { color: #e8f4ff; }
          .grade-good { color: #3d5290; }
          .grade-usable { color: #e08aa5; }
          .grade-risky { color: #8a6233; }
          .detail-grid { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; margin-bottom: 20px; }
          .detail { display: flex; justify-content: space-between; padding: 8px 12px; }
          .detail-label { color: rgba(232,244,255,0.12); font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; }
          .detail-value { font-variant-numeric: tabular-nums; font-weight: 500; }
          .section-info { padding: 12px 0; margin-bottom: 12px; }
          .si-title { font-weight: 500; margin-bottom: 4px; }
          .si-meta { font-size: 0.625rem; color: rgba(232,244,255,0.12); display: flex; gap: 6px; flex-wrap: wrap; font-variant-numeric: tabular-nums; }
          .dot { color: rgba(232,244,255,0.06); }
          .actions { margin-top: 24px; display: flex; gap: 12px; align-items: center; }
          .badge { padding: 4px 10px; font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.1em; }
          .badge.ok { color: #e8f4ff; }
          .badge.pending { color: #ffb45e; }
          .btn { padding: 6px 16px; background: transparent; color: #e8f4ff; border: none; font-family: 'IBM Plex Mono', monospace; font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; cursor: pointer; text-decoration: none; transition: color 0.2s; }
          .btn:hover { color: #ffb45e; }
          a { color: #3d5290; }
          a:hover { color: #ffb45e; }
        CSS
      end
    end
  end
end
