module Triptych
  module Ops
    class TakesIndex < Phlex::HTML
      def initialize(takes:, stats:, params: {})
        @takes = takes
        @stats = stats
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
        title { "Triptych Ops — Takes" }
        meta(name: "viewport", content: "width=device-width, initial-scale=1")
        link(rel: "preconnect", href: "https://fonts.googleapis.com")
        link(rel: "preconnect", href: "https://fonts.gstatic.com", crossorigin: true)
        link(rel: "stylesheet", href: "https://fonts.googleapis.com/css2?family=Saira+Stencil+One&family=IBM+Plex+Mono:wght@400;500;600&display=swap")
        style { raw(Phlex::SGML::SafeValue.new(css)) }
      end

      def render_body
        header(class: "topbar") do
          h1 { "Triptych Ops" }
          nav do
            a(href: "/trip/ops/takes") { "Takes" }
          end
        end

        div(class: "stats-bar") do
          stat_chip("Total", @stats[:total])
          stat_chip("Ready", @stats[:ready], "ready")
          stat_chip("Pending", @stats[:pending], "pending")
          stat_chip("Failed", @stats[:failed], "failed")
          stat_chip("Sections", @stats[:sections])
        end

        div(class: "filters") do
          a(href: "/trip/ops/takes", class: status_filter_class(nil)) { "All" }
          a(href: "/trip/ops/takes?status=ready", class: status_filter_class("ready")) { "Ready" }
          a(href: "/trip/ops/takes?status=pending", class: status_filter_class("pending")) { "Pending" }
          a(href: "/trip/ops/takes?status=failed", class: status_filter_class("failed")) { "Failed" }
        end

        table(class: "takes-table") do
          thead do
            tr do
              th { "Work" }
              th { "Kind" }
              th { "BPM" }
              th { "Duration" }
              th { "Sections" }
              th { "Status" }
              th { "Confidence" }
            end
          end
          tbody do
            @takes.each do |take|
              tr(class: "take-row #{take.segment_status}") do
                td { a(href: "/trip/ops/takes/#{take.id}") { take.work&.title || "—" } }
                td { take.kind }
                td { take.bpm&.round(1) || "—" }
                td { format_duration(take.duration_seconds) }
                td { take.sections.size }
                td(class: "status-#{take.segment_status}") { take.segment_status }
                td { avg_confidence(take) }
              end
            end
          end
        end
      end

      def stat_chip(label, value, klass = nil)
        span(class: "chip #{klass}") { "#{label}: #{value}" }
      end

      def status_filter_class(active)
        @params["status"] == active ? "filter active" : "filter"
      end

      def format_duration(seconds)
        return "—" unless seconds
        m = (seconds / 60).to_i
        s = (seconds % 60).round
        "#{m}:#{s.to_s.rjust(2, '0')}"
      end

      def avg_confidence(take)
        return "—" if take.sections.empty?
        avg = take.sections.average(:confidence)
        avg ? "#{(avg * 100).round}%" : "—"
      end

      def css
        <<~CSS
          * { margin: 0; padding: 0; box-sizing: border-box; }
          body { font-family: 'IBM Plex Mono', ui-monospace, monospace; background: #04040a; color: #e8f4ff; font-size: 0.6875rem; line-height: 1.5; }
          .topbar { display: flex; align-items: center; gap: 16px; padding: 12px 24px; }
          .topbar h1 { font-family: 'Saira Stencil One', Impact, sans-serif; font-size: 0.75rem; letter-spacing: 0.24em; text-transform: uppercase; }
          .topbar nav a { color: #3d5290; text-decoration: none; margin-right: 12px; font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; }
          .topbar nav a:hover { color: #ffb45e; }
          .stats-bar { display: flex; gap: 8px; padding: 12px 24px; }
          .chip { padding: 4px 10px; font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.1em; color: rgba(232,244,255,0.12); }
          .chip.ready { color: #e8f4ff; }
          .chip.pending { color: #ffb45e; }
          .chip.failed { color: #8a6233; }
          .filters { display: flex; gap: 4px; padding: 8px 24px; }
          .filter { padding: 4px 12px; font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; text-decoration: none; color: rgba(232,244,255,0.12); }
          .filter.active { color: #ffb45e; }
          .filter:hover { color: #e8f4ff; }
          .takes-table { width: 100%; border-collapse: collapse; }
          .takes-table th { text-align: left; padding: 8px 24px; font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; color: rgba(232,244,255,0.12); border-bottom: 1px solid rgba(232,244,255,0.12); }
          .takes-table td { padding: 8px 24px; border-bottom: 1px solid rgba(232,244,255,0.06); font-variant-numeric: tabular-nums; }
          .takes-table tr:hover { background: rgba(16,26,60,0.3); }
          .take-row a { color: #e8f4ff; text-decoration: none; }
          .take-row a:hover { color: #ffb45e; }
          .status-ready { color: #e8f4ff; }
          .status-pending { color: #ffb45e; }
          .status-failed { color: #8a6233; }
        CSS
      end
    end
  end
end
