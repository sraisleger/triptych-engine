module Triptych
  module Panel
    class Deal < Phlex::HTML
      def initialize(candidates:, session:)
        @candidates = candidates
        @session = session
      end

      def view_template
        div(id: "triptych-deal", class: "deal-panel") do
          div(class: "deal-header") do
            span(class: "deal-title") { "The Deal" }
            span(class: "deal-sub") { "4 options, always live" }
          end

          div(class: "deal-slots") do
            @candidates.each_with_index do |candidate, i|
              render DealSlot.new(candidate: candidate, slot_index: i + 1, session: @session)
            end
          end
        end
      end
    end
  end
end
