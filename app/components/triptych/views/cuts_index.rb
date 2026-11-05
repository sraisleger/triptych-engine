module Triptych
  module Views
    class CutsIndex < Phlex::HTML
      def initialize(cuts:)
        @cuts = cuts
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
        title { "Triptych — Cuts" }
        meta(name: "viewport", content: "width=device-width, initial-scale=1")
        link(rel: "preconnect", href: "https://fonts.googleapis.com")
        link(rel: "preconnect", href: "https://fonts.gstatic.com", crossorigin: true)
        link(rel: "stylesheet", href: "https://fonts.googleapis.com/css2?family=Saira+Stencil+One&family=IBM+Plex+Mono:wght@400;500;600&display=swap")
        style { raw(Phlex::SGML::SafeValue.new(css)) }
      end

      def render_body
        div(class: "container") do
          h1 { "Cuts" }

          if @cuts.empty?
            div(class: "empty") { "No cuts yet. Finalize a session to create one." }
          else
            table(class: "cut-table") do
              thead do
                tr do
                  th { "ID" }
                  th { "Slug" }
                  th { "Duration" }
                  th { "Seams" }
                  th { "State" }
                  th { "Published" }
                  th { "Created" }
                  th { "Actions" }
                end
              end
              tbody do
                @cuts.each do |cut|
                  tr(class: "state-#{cut.render_state}") do
                    td { a(href: "/trip/cuts/#{cut.id}") { "##{cut.id}" } }
                    td { cut.slug }
                    td { format_duration(cut.duration_seconds) }
                    td { cut.seam_count.to_s }
                    td(class: "state-cell") { cut.render_state }
                    td(class: "pub-cell") { cut.published_to_blish? ? "✓" : "—" }
                    td { cut.created_at&.strftime("%b %d, %H:%M") }
                    td do
                      if cut.ready?
                        a(href: "/trip/cuts/#{cut.id}/download", class: "btn-sm") { "Download" }
                      elsif cut.render_state == "rendering"
                        span(class: "badge rendering") { "Rendering…" }
                      elsif cut.render_state == "pending"
                        span(class: "badge pending") { "Queued" }
                      elsif cut.render_state == "failed"
                        span(class: "badge failed") { "Failed" }
                      end
                    end
                  end
                end
              end
            end
          end
        end
      end

      def format_duration(seconds)
        return "—" unless seconds && seconds > 0
        m = (seconds / 60).to_i
        s = (seconds % 60).round
        "#{m}:#{s.to_s.rjust(2, '0')}"
      end

      def css
        <<~CSS
          * { margin: 0; padding: 0; box-sizing: border-box; }
          body { font-family: 'IBM Plex Mono', ui-monospace, monospace; background: #04040a; color: #e8f4ff; font-size: 0.6875rem; line-height: 1.5; }
          .container { max-width: 900px; margin: 0 auto; padding: 40px; }
          h1 { font-family: 'Saira Stencil One', Impact, sans-serif; font-size: clamp(1.75rem, 5vw, 2.125rem); letter-spacing: 0.24em; text-transform: uppercase; margin-bottom: 24px; }
          .empty { padding: 24px; text-align: center; color: rgba(232,244,255,0.12); }
          table { width: 100%; border-collapse: collapse; }
          th { text-align: left; padding: 8px; border-bottom: 1px solid rgba(232,244,255,0.12); font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; color: rgba(232,244,255,0.12); }
          td { padding: 8px; border-bottom: 1px solid rgba(232,244,255,0.06); font-variant-numeric: tabular-nums; }
          tr:hover { background: rgba(16,26,60,0.3); }
          .state-ready { border-left: 1px solid #e8f4ff; }
          .state-rendering { border-left: 1px solid #ffb45e; }
          .state-pending { border-left: 1px solid rgba(232,244,255,0.12); }
          .state-failed { border-left: 1px solid #8a6233; }
          .state-cell { text-transform: uppercase; font-size: 0.625rem; letter-spacing: 0.14em; }
          .pub-cell { color: #3d5290; text-align: center; }
          .badge { padding: 2px 8px; font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.1em; }
          .badge.rendering { color: #ffb45e; }
          .badge.pending { color: rgba(232,244,255,0.12); }
          .badge.failed { color: #8a6233; }
          .btn-sm { padding: 4px 10px; color: #e8f4ff; text-decoration: none; font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.1em; }
          .btn-sm:hover { color: #ffb45e; }
          a { color: #3d5290; text-decoration: none; }
          a:hover { color: #ffb45e; }
        CSS
      end
    end
  end
end
