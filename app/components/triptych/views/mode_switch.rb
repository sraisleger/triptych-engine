module Triptych
  module Views
    class ModeSwitch < Phlex::HTML
      MODES = %w[masters split_track multitrack].freeze

      def initialize(session:)
        @session = session
      end

      def view_template
        div(class: "mode-switch",
            "data-controller": "triptych--mode",
            "data-triptych--mode-session-id-value": @session.id.to_s) do
          MODES.each do |mode|
            active = @session.stream_mode == mode
            button(
              class: "mode-btn#{' active' if active}",
              "data-mode": mode,
              "data-action": "click->triptych--mode#switch"
            ) { mode.humanize }
          end
        end
      end
    end
  end
end
