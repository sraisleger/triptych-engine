module Triptych
  module Panel
    class Past < Phlex::HTML
      def initialize(session:)
        @session = session
      end

      def view_template
        div(id: "triptych-past", class: "panel-past") do
          div(class: "panel-label") { "Past" }

          cut = @session.cuts.first
          events = cut ? cut.cut_events.ordered.last(3).to_a : []

          if events.empty?
            div(class: "past-empty") { "Nothing yet" }
          else
            events.each do |event|
              render_past_chip(event)
            end
          end
        end
      end

      private

      def render_past_chip(event)
        div(class: "past-chip kind-#{event.kind}") do
          case event.kind
          when "seam"
            span(class: "chip-icon") { "⇄" }
            span(class: "chip-label") { event.take&.work&.title&.truncate(18) || "seam" }
          when "segment"
            span(class: "chip-icon") { "♪" }
            span(class: "chip-label") { event.take&.work&.title&.truncate(18) || "segment" }
          when "feedback"
            action = event.payload&.dig("action") || event.payload&.dig(:action)
            span(class: "chip-icon") { action == "hold" ? "✓" : "✗" }
            span(class: "chip-label") { action || "feedback" }
          else
            span(class: "chip-icon") { "·" }
            span(class: "chip-label") { event.kind }
          end
        end
      end
    end
  end
end
