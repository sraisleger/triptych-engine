module Triptych
  module Views
    module Spreads
      class SpreadSheet < Triptych::ApplicationComponent
        def initialize(spread:)
          @spread = spread
        end

        def view_template
          return unless @spread
          details(class: "cyc-spread-sheet") do
            summary(class: "cyc-sheet-summary") do
              span(class: "cyc-section-label") { "Today's Spread" }
              div(class: "cyc-sheet-meta") do
                span(class: "cyc-sheet-anchor") { @spread.anchor_card_name }
                svg(class: "cyc-chevron",
                    fill: "none", viewBox: "0 0 24 24", stroke: "currentColor", "stroke-width": "2") do
                  path(stroke_linecap: "round", stroke_linejoin: "round", d: "M19 9l-7 7-7-7")
                end
              end
            end

            div(class: "cyc-sheet-body") do
              @spread.phase_cards.each do |card|
                div(class: "cyc-sheet-row") do
                  span(class: class_names("cyc-sheet-phase", phase_color(card.phase))) do
                    card.phase.humanize
                  end
                  span(class: "cyc-sheet-card") { card.card_name }
                  if card.reversed?
                    span(class: "cyc-sheet-rev") { "rev" }
                  end
                end
              end
            end
          end
        end

        private

        def phase_color(phase)
          {
            "opening"       => "text-cobalt-light",
            "rising_action" => "text-cobalt-light",
            "midpoint"      => "text-rose-light",
            "climax"        => "text-cyc-white",
            "resolution"    => "cyc-resolution"
          }[phase] || "cyc-resolution"
        end
      end
    end
  end
end
