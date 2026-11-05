module Triptych
  module Ops
    class SeamsIndex < Phlex::HTML
      def initialize(seams:, params:)
        @seams = seams
        @params = params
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
        title { "Triptych Ops — Seams" }
        meta(name: "viewport", content: "width=device-width, initial-scale=1")
        link(rel: "preconnect", href: "https://fonts.googleapis.com")
        link(rel: "preconnect", href: "https://fonts.gstatic.com", crossorigin: true)
        link(rel: "stylesheet", href: "https://fonts.googleapis.com/css2?family=Saira+Stencil+One&family=IBM+Plex+Mono:wght@400;500;600&display=swap")
        style { raw(Phlex::SGML::SafeValue.new(css)) }
      end

      def render_body
        div(class: "container") do
          h1 { "Seam Matrix" }

          div(class: "stats") do
            span { "Total: #{Triptych::Seam.count}" }
            span(class: "sep") { "|" }
            span { "Excellent: #{Triptych::Seam.excellent.count}" }
            span(class: "sep") { "|" }
            span { "Good+: #{Triptych::Seam.good_or_better.count}" }
            span(class: "sep") { "|" }
            span { "Usable+: #{Triptych::Seam.usable_or_better.count}" }
          end

          div(class: "filters") do
            Triptych::Seam::RELATIONS.each do |rel|
              active = @params[:relation] == rel
              a(href: "/trip/ops/seams?relation=#{rel}", class: "filter#{' active' if active}") { rel.capitalize }
            end
            a(href: "/trip/ops/seams", class: "filter") { "All" }
          end

          table(class: "seam-table") do
            thead do
              tr do
                th { "ID" }
                th { "Relation" }
                th { "From" }
                th { "To" }
                th { "Score" }
                th { "Grade" }
                th { "Strategy" }
                th { "Offset" }
                th { "Tempo Δ" }
              end
            end
            tbody do
              @seams.each do |seam|
                tr(class: "grade-#{seam.grade}") do
                  td { a(href: "/trip/ops/seams/#{seam.id}") { seam.id.to_s } }
                  td { seam.relation }
                  td { "#{seam.from_section.take.work&.title&.truncate(30)} (#{seam.from_section.kind})" }
                  td { "#{seam.to_section.take.work&.title&.truncate(30)} (#{seam.to_section.kind})" }
                  td(class: "score") { seam.effective_score&.round(3).to_s }
                  td(class: "grade-cell") { seam.grade }
                  td { seam.bridge_strategy }
                  td { "#{seam.offset_ms}ms" }
                  td { "#{((seam.tempo_ratio - 1) * 100).round(1)}%" }
                end
              end
            end
          end
        end
      end

      def css
        <<~CSS
          * { margin: 0; padding: 0; box-sizing: border-box; }
          body { font-family: 'IBM Plex Mono', ui-monospace, monospace; background: #04040a; color: #e8f4ff; font-size: 0.6875rem; line-height: 1.5; }
          .container { max-width: 1200px; margin: 0 auto; padding: 24px; }
          h1 { font-family: 'Saira Stencil One', Impact, sans-serif; font-size: clamp(1.75rem, 5vw, 2.125rem); letter-spacing: 0.24em; text-transform: uppercase; margin-bottom: 12px; }
          .stats { display: flex; gap: 8px; margin-bottom: 16px; font-size: 0.625rem; color: rgba(232,244,255,0.12); text-transform: uppercase; letter-spacing: 0.1em; }
          .sep { color: rgba(232,244,255,0.06); }
          .filters { display: flex; gap: 8px; margin-bottom: 16px; }
          .filter { padding: 4px 12px; color: rgba(232,244,255,0.12); text-decoration: none; font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; }
          .filter.active { color: #ffb45e; }
          .filter:hover { color: #e8f4ff; }
          table { width: 100%; border-collapse: collapse; }
          th { text-align: left; padding: 8px; border-bottom: 1px solid rgba(232,244,255,0.12); font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; color: rgba(232,244,255,0.12); }
          td { padding: 6px 8px; border-bottom: 1px solid rgba(232,244,255,0.06); font-variant-numeric: tabular-nums; }
          tr:hover { background: rgba(16,26,60,0.3); }
          .grade-excellent { border-left: 1px solid #e8f4ff; }
          .grade-good { border-left: 1px solid #3d5290; }
          .grade-usable { border-left: 1px solid #e08aa5; }
          .grade-risky { border-left: 1px solid #8a6233; }
          .score { font-variant-numeric: tabular-nums; font-weight: 600; }
          .grade-cell { text-transform: uppercase; font-size: 0.625rem; letter-spacing: 0.14em; font-weight: 600; }
          a { color: #3d5290; text-decoration: none; }
          a:hover { color: #ffb45e; }
        CSS
      end
    end
  end
end
