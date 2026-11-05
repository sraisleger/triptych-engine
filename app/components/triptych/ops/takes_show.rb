module Triptych
  module Ops
    class TakesShow < Phlex::HTML
      def initialize(take:, sections:)
        @take = take
        @sections = sections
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
        title { "Triptych Ops — #{@take.work&.title}" }
        meta(name: "viewport", content: "width=device-width, initial-scale=1")
        link(rel: "preconnect", href: "https://fonts.googleapis.com")
        link(rel: "preconnect", href: "https://fonts.gstatic.com", crossorigin: true)
        link(rel: "stylesheet", href: "https://fonts.googleapis.com/css2?family=Saira+Stencil+One&family=IBM+Plex+Mono:wght@400;500;600&display=swap")
        style { raw(Phlex::SGML::SafeValue.new(css)) }
      end

      def render_body
        header(class: "topbar") do
          a(href: "/trip/ops/takes", class: "back") { "← Takes" }
          h1 { @take.work&.title || "Unknown" }
          span(class: "kind-badge") { @take.kind }
        end

        div(class: "meta-grid") do
          meta_item("BPM", @take.bpm&.round(1))
          meta_item("Duration", format_duration(@take.duration_seconds))
          meta_item("Key", @take.key_signature)
          meta_item("Status", @take.segment_status, "status-#{@take.segment_status}")
          meta_item("Sections", @sections.size)
          meta_item("Avg Confidence", avg_confidence)
          meta_item("Detector", @sections.first&.detector_version)
          meta_item("Stems", @take.stems.size)
        end

        div(class: "timeline-wrap") do
          h2 { "Section Grid" }
          div(class: "timeline") do
            @sections.each do |s|
              render_section(s)
            end
          end
        end

        div(class: "sections-list") do
          h2 { "Sections" }
          table(class: "sections-table") do
            thead do
              tr do
                th { "#" }
                th { "Kind" }
                th { "Start" }
                th { "End" }
                th { "Duration" }
                th { "Energy" }
                th { "Onset" }
                th { "Vocal" }
                th { "Conf" }
              end
            end
            tbody do
              @sections.each do |s|
                tr(class: "kind-#{s.kind}") do
                  td { s.position.to_s }
                  td(class: "kind-label") { s.kind }
                  td { format_time(s.start_time) }
                  td { format_time(s.end_time) }
                  td { format_duration(s.duration) }
                  td { energy_bar(s.energy) }
                  td { s.onset_density&.round(3) }
                  td { s.vocal_present ? "yes" : "—" }
                  td { s.confidence ? "#{(s.confidence * 100).round}%" : "—" }
                end
              end
            end
          end
        end
      end

      def render_section(s)
        duration = @take.duration_seconds || 1
        width_pct = ((s.end_time - s.start_time) / duration * 100).round(2)
        left_pct = (s.start_time / duration * 100).round(2)
        div(
          class: "section-block kind-#{s.kind}",
          style: "left: #{left_pct}%; width: #{width_pct}%;",
          title: "#{s.kind} — #{format_time(s.start_time)} to #{format_time(s.end_time)}"
        ) do
          span(class: "section-label") { s.kind }
        end
      end

      def meta_item(label, value, klass = nil)
        div(class: "meta-item") do
          span(class: "meta-label") { label }
          span(class: "meta-value #{klass}") { value.to_s }
        end
      end

      def energy_bar(value)
        return "—" unless value
        pct = (value * 200).round
        pct = [pct, 100].min
        span(class: "energy-bar-wrap") do
          span(class: "energy-bar-fill", style: "width: #{pct}%")
        end
      end

      def format_duration(seconds)
        return "—" unless seconds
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

      def avg_confidence
        return "—" if @sections.empty?
        avg = @sections.average(:confidence)
        avg ? "#{(avg * 100).round}%" : "—"
      end

      def css
        <<~CSS
          * { margin: 0; padding: 0; box-sizing: border-box; }
          body { font-family: 'IBM Plex Mono', ui-monospace, monospace; background: #04040a; color: #e8f4ff; font-size: 0.6875rem; line-height: 1.5; }
          .topbar { display: flex; align-items: center; gap: 12px; padding: 12px 24px; }
          .topbar h1 { font-family: 'Saira Stencil One', Impact, sans-serif; font-size: 0.75rem; letter-spacing: 0.24em; text-transform: uppercase; }
          .back { color: #3d5290; text-decoration: none; font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; }
          .back:hover { color: #ffb45e; }
          .kind-badge { padding: 2px 8px; font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; color: #3d5290; }
          .meta-grid { display: grid; grid-template-columns: repeat(4, 1fr); gap: 1px; background: rgba(232,244,255,0.06); margin: 0; }
          .meta-item { background: #04040a; padding: 10px 24px; display: flex; flex-direction: column; gap: 2px; }
          .meta-label { font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; color: rgba(232,244,255,0.12); }
          .meta-value { font-size: 0.6875rem; font-variant-numeric: tabular-nums; font-weight: 500; }
          .status-ready { color: #e8f4ff; }
          .status-pending { color: #ffb45e; }
          .status-failed { color: #8a6233; }
          .timeline-wrap { padding: 16px 24px; }
          .timeline-wrap h2 { font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; color: rgba(232,244,255,0.12); margin-bottom: 8px; }
          .timeline { position: relative; height: 40px; overflow: hidden; }
          .section-block { position: absolute; top: 0; bottom: 0; display: flex; align-items: center; justify-content: center; border-right: 1px solid #04040a; overflow: hidden; }
          .section-label { font-size: 0.625rem; text-transform: uppercase; white-space: nowrap; }
          .kind-intro { background: #101a3c; }
          .kind-verse { background: #2a3a6f; }
          .kind-chorus { background: #5b2c46; }
          .kind-bridge { background: #33204a; }
          .kind-instrumental { background: #101a3c; }
          .kind-outro { background: #060714; }
          .sections-list { padding: 16px 24px; }
          .sections-list h2 { font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; color: rgba(232,244,255,0.12); margin-bottom: 8px; }
          .sections-table { width: 100%; border-collapse: collapse; }
          .sections-table th { text-align: left; padding: 6px 12px; font-size: 0.625rem; text-transform: uppercase; letter-spacing: 0.14em; color: rgba(232,244,255,0.12); border-bottom: 1px solid rgba(232,244,255,0.12); }
          .sections-table td { padding: 6px 12px; border-bottom: 1px solid rgba(232,244,255,0.06); font-variant-numeric: tabular-nums; }
          .kind-label { font-weight: 500; }
          .energy-bar-wrap { display: inline-block; width: 60px; height: 1px; background: rgba(232,244,255,0.12); overflow: hidden; }
          .energy-bar-fill { display: block; height: 100%; background: #e8f4ff; }
        CSS
      end
    end
  end
end
