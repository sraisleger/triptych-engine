module Triptych
  module Views
    class CutRibbon < Phlex::HTML
      def initialize(session:)
        @session = session
      end

      def view_template
        div(id: "triptych-cut-ribbon", class: "cut-ribbon",
            "data-controller": "triptych--ribbon") do
          div(class: "ribbon-label") { "Cut" }

          cut = @session.cuts.first
          events = cut ? cut.cut_events.ordered.to_a : []

          if events.empty?
            span(class: "ribbon-empty") { "—" }
          else
            events.each do |event|
              render_chip(event)
            end
          end
        end
      end

      private

      def render_chip(event)
        div(class: "cut-chip kind-#{event.kind}",
            title: chip_title(event),
            "data-cut-time": event.cut_time&.to_s) do
          case event.kind
          when "seam"
            span { "⇄" }
          when "segment"
            span { "♪" }
          when "feedback"
            action = event.payload&.dig("action") || event.payload&.dig(:action)
            span { action == "hold" ? "✓" : "✗" }
          else
            span { "·" }
          end
        end
      end

      def chip_title(event)
        case event.kind
        when "seam"
          "Seam ##{event.seam_id} at #{event.cut_time&.round(1)}s"
        when "segment"
          "#{event.take&.work&.title || 'Unknown'} §#{event.section_position}"
        when "feedback"
          action = event.payload&.dig("action") || event.payload&.dig(:action)
          "#{action} at #{event.cut_time&.round(1)}s"
        else
          event.kind
        end
      end
    end
  end
end
