module Triptych
  module Views
    module Spreads
      class FacedownCard < Triptych::ApplicationComponent
        def initialize(position:)
          @position = position
        end

        def view_template
          button(
            class: "triptych-facedown",
            data: {
              triptych__spread_target: "card",
              action: "click->triptych--spread#select",
              position: @position
            }
          ) do
            div(class: "cyc-facedown-mark") do
              span { "✦" }
            end
          end
        end
      end
    end
  end
end
