module Triptych
  module Views
    class SectionTimeline < Phlex::HTML
      def initialize(session:, take:)
        @session = session
        @take = take
      end

      def view_template
        div(class: "section-timeline",
            "data-controller": "triptych--timeline",
            "data-triptych--timeline-target": "timeline") do
          div(class: "timeline-track") do
            # Section segments
            duration = @take.duration_seconds || 1
            @take.sections.ordered.each do |s|
              width_pct = ((s.end_time - s.start_time) / duration * 100).round(2)
              div(
                class: "tl-segment kind-#{s.kind}",
                style: "width: #{width_pct}%;",
                title: "#{s.kind} — #{format_time(s.start_time)} → #{format_time(s.end_time)}",
                "data-start-time": s.start_time.to_s,
                "data-action": "click->triptych--transport#seekTo"
              ) do
                span(class: "tl-kind") { s.kind[0] }
              end
            end

            # Seam markers (committed seams in this cut)
            render_seam_markers(duration)

            # Armed indicator
            render_armed_indicator(duration)
          end

          # Progress overlay
          div(class: "tl-progress", "data-triptych--transport-target": "progress", style: "width: 0%")
        end
      end

      private

      def render_seam_markers(duration)
        cut = @session.cuts.first
        return unless cut
        cut.cut_events.where(kind: "seam").each do |event|
          next unless event.cut_time
          left_pct = (event.cut_time / duration * 100).round(2)
          div(class: "tl-seam-marker", style: "left: #{left_pct}%;",
              title: "Seam ##{event.seam_id} at #{event.cut_time.round(1)}s")
        end
      end

      def render_armed_indicator(duration)
        # Check for armed splice — a seam event without a corresponding segment after it
        # For now, this is a placeholder that the Stimulus controller can populate
        div(id: "triptych-armed", class: "tl-armed", style: "display: none;")
      end

      def format_time(seconds)
        return "0:00" unless seconds
        m = (seconds / 60).to_i
        s = (seconds % 60).round(2)
        "#{m}:#{s.to_s.rjust(5, '0')}"
      end
    end
  end
end
