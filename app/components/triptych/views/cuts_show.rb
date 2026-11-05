module Triptych
  module Views
    class CutsShow < Phlex::HTML
      def initialize(cut:)
        @cut = cut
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
        title { "Triptych — Cut ##{@cut.id}" }
        meta(name: "viewport", content: "width=device-width, initial-scale=1")
        link(rel: "preconnect", href: "https://fonts.googleapis.com")
        link(rel: "preconnect", href: "https://fonts.gstatic.com", crossorigin: true)
        link(rel: "stylesheet", href: "https://fonts.googleapis.com/css2?family=Saira+Stencil+One&family=IBM+Plex+Mono:wght@400;500;600&display=swap")
        style { raw(Phlex::SGML::SafeValue.new(css)) }
      end

      def render_body
        div(class: "container") do
          a(href: "/trip/cuts", class: "back") { "← Back to cuts" }

          div(class: "header") do
            h1 { "Cut ##{@cut.id}" }
            div(class: "slug") { @cut.slug }
          end

          div(class: "state-badge state-#{@cut.render_state}") { @cut.render_state.upcase }

          div(class: "detail-grid") do
            render_detail("Duration", format_duration(@cut.duration_seconds))
            render_detail("Seams", @cut.seam_count.to_s)
            render_detail("Events", @cut.cut_events.count.to_s)
            render_detail("Session", "##{@cut.session_id}")
            render_detail("Forked from", @cut.forked_from_id ? "##{@cut.forked_from_id}" : "—")
            render_detail("Created", @cut.created_at&.strftime("%b %d, %Y %H:%M"))
          end

          if @cut.waveform_path && File.exist?(@cut.waveform_path)
            div(class: "waveform") do
              img(src: "/trip/cuts/#{@cut.id}/waveform", alt: "Waveform")
            end
          end

          div(class: "actions") do
            if @cut.ready?
              a(href: "/trip/cuts/#{@cut.id}/download", class: "btn btn-primary") { "Download FLAC" }
            elsif @cut.render_state == "rendering"
              span(class: "badge rendering") { "Rendering in progress…" }
            elsif @cut.render_state == "pending"
              span(class: "badge pending") { "Export queued" }
            elsif @cut.render_state == "failed"
              span(class: "badge failed") { "Export failed" }
            end

            form(action: "/trip/cuts/#{@cut.id}/fork", method: "post", style: "display:inline") do
              button(type: "submit", class: "btn") { "Fork" }
            end

            if @cut.published_to_blish?
              span(class: "badge published") { "Published" }
            else
              form(action: "/trip/cuts/#{@cut.id}/publish", method: "post", style: "display:inline",
                   "data-turbo-confirm": "Publish this cut to Blish?") do
                button(type: "submit", class: "btn btn-publish") { "Publish" }
              end
            end
          end

          if @cut.published_to_blish?
            pub = @cut.blish_publication
            div(class: "publication-info") do
              span(class: "pub-label") { "Blish: " }
              span(class: "pub-value") { pub.metadata&.dig('book_slug') || '—' }
              span(class: "pub-dot") { " · " }
              span(class: "pub-value") { pub.published_at&.strftime('%b %d, %H:%M') || '—' }
            end
            if pub.metadata&.dig('export_dir')
              div(class: "publication-info") do
                span(class: "pub-label") { "Export: " }
                span(class: "pub-value") { pub.metadata['export_dir'] }
              end
            end
          end

          h2 { "EDL" }
          div(class: "edl") do
            @cut.cut_events.ordered.each do |event|
              div(class: "edl-row kind-#{event.kind}") do
                span(class: "edl-pos") { event.position.to_s }
                span(class: "edl-kind") { event.kind }
                if event.take
                  span(class: "edl-take") { event.take.work&.title&.truncate(30) || "Unknown" }
                end
                if event.seam
                  span(class: "edl-seam") { "seam ##{event.seam_id}" }
                end
                if event.cut_time
                  span(class: "edl-time") { format_time(event.cut_time) }
                end
                if event.section_position
                  span(class: "edl-section") { "§#{event.section_position}" }
                end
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

      def format_duration(seconds)
        return "—" unless seconds && seconds > 0
        m = (seconds / 60).to_i
        s = (seconds % 60).round
        "#{m}:#{s.to_s.rjust(2, '0')}"
      end

      def format_time(seconds)
        return "—" unless seconds
        m = (seconds / 60).to_i
        s = (seconds % 60).round(2)
        "#{m}:#{s.to_s.rjust(5, '0')}"
      end

      def css
        <<~CSS
          * { margin: 0; padding: 0; box-sizing: border-box; }
          body { font-family: 'IBM Plex Mono', ui-monospace, monospace; background: #04040a; color: #e8f4ff; font-size: 0.6875rem; line-height: 1.5; }
          .container { max-width: 800px; margin: 0 auto; padding: 40px; }
          .back { color: #3d5290; text-decoration: none; font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; display: block; margin-bottom: 16px; }
          .back:hover { color: #ffb45e; }
          .header { display: flex; align-items: baseline; gap: 12px; margin-bottom: 8px; }
          h1 { font-family: 'Saira Stencil One', Impact, sans-serif; font-size: clamp(1.75rem, 5vw, 2.125rem); letter-spacing: 0.24em; text-transform: uppercase; }
          .slug { font-size: 0.625rem; color: rgba(232,244,255,0.12); }
          h2 { font-family: 'IBM Plex Mono', monospace; font-size: 0.75rem; text-transform: uppercase; letter-spacing: 0.14em; margin: 24px 0 8px; color: rgba(232,244,255,0.12); }
          .state-badge { display: inline-block; padding: 4px 12px; font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; font-weight: 600; margin-bottom: 20px; }
          .state-ready { color: #e8f4ff; }
          .state-rendering { color: #ffb45e; }
          .state-pending { color: rgba(232,244,255,0.12); }
          .state-failed { color: #8a6233; }
          .detail-grid { display: grid; grid-template-columns: 1fr 1fr 1fr; gap: 8px; margin-bottom: 20px; }
          .detail { display: flex; flex-direction: column; padding: 8px 12px; }
          .detail-label { color: rgba(232,244,255,0.12); font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; }
          .detail-value { font-variant-numeric: tabular-nums; font-weight: 500; margin-top: 2px; }
          .waveform { margin: 16px 0; }
          .waveform img { width: 100%; }
          .actions { display: flex; gap: 12px; align-items: center; margin: 20px 0; }
          .btn { padding: 8px 16px; background: transparent; color: #e8f4ff; border: none; font-family: 'IBM Plex Mono', monospace; font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; cursor: pointer; text-decoration: none; transition: color 0.2s; }
          .btn:hover { color: #ffb45e; }
          .btn-primary { color: #e8f4ff; }
          .btn-primary:hover { color: #ffb45e; }
          .badge { padding: 4px 10px; font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.1em; }
          .badge.rendering { color: #ffb45e; }
          .badge.pending { color: rgba(232,244,255,0.12); }
          .badge.failed { color: #8a6233; }
          .badge.published { color: #3d5290; text-transform: uppercase; letter-spacing: 0.14em; }
          .btn-publish { color: #3d5290; }
          .btn-publish:hover { color: #ffb45e; }
          .publication-info { margin-top: 8px; font-size: 0.625rem; color: rgba(232,244,255,0.42); }
          .pub-label { text-transform: uppercase; letter-spacing: 0.14em; }
          .pub-dot { color: rgba(232,244,255,0.12); }
          .edl { padding: 12px 0; }
          .edl-row { display: flex; gap: 12px; padding: 6px 0; border-bottom: 1px solid rgba(232,244,255,0.06); font-size: 0.6875rem; align-items: center; }
          .edl-row:last-child { border-bottom: none; }
          .edl-pos { color: rgba(232,244,255,0.12); font-variant-numeric: tabular-nums; width: 24px; }
          .edl-kind { text-transform: uppercase; font-size: 0.625rem; letter-spacing: 0.14em; font-weight: 600; color: #3d5290; width: 60px; }
          .kind-seam .edl-kind { color: #ffb45e; }
          .kind-feedback .edl-kind { color: #e08aa5; }
          .edl-take { color: #e8f4ff; }
          .edl-seam { color: rgba(232,244,255,0.12); font-size: 0.625rem; }
          .edl-time { color: rgba(232,244,255,0.12); font-variant-numeric: tabular-nums; margin-left: auto; }
          .edl-section { color: rgba(232,244,255,0.12); font-size: 0.625rem; }
          a { color: #3d5290; }
          a:hover { color: #ffb45e; }
        CSS
      end
    end
  end
end
