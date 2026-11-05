module Triptych
  module Views
    class MixerDrawer < Phlex::HTML
      def initialize(take:, session:)
        @take = take
        @session = session
      end

      def view_template
        div(id: "triptych-mixer", class: "mixer-drawer",
            "data-controller": "triptych--mixer",
            "data-triptych--mixer-session-id-value": @session.id.to_s,
            "data-triptych--mixer-take-id-value": @take.id.to_s) do
          div(class: "mixer-header") do
            span(class: "mixer-title") { "Mixer" }
            span(class: "mixer-mode") { @session.stream_mode }
          end

          div(class: "mixer-strips") do
            @take.stems.order(:role).limit(8).each do |stem|
              render StemStrip.new(stem: stem)
            end
          end

          div(class: "mixer-footer") do
            span(class: "mixer-note") { "Changes apply at next boundary" }
            button(class: "mixer-reset", "data-action": "click->triptych--mixer#reset") { "Reset" }
          end
        end
      end
    end

    class StemStrip < Phlex::HTML
      def initialize(stem:)
        @stem = stem
      end

      def view_template
        div(class: "stem-strip#{' sparse' if @stem.sparse}",
            "data-stem-id": @stem.id.to_s,
            "data-stem-role": @stem.role) do
          div(class: "ss-label") { @stem.role.humanize }
          div(class: "ss-controls") do
            input(type: "range", class: "ss-fader",
                  min: "0", max: "100", value: fader_value,
                  "data-triptych--mixer-target": "fader",
                  "data-stem-id": @stem.id.to_s,
                  "data-action": "input->triptych--mixer#updateGain")
            span(class: "ss-gain", "data-triptych--mixer-target": "gainDisplay") { gain_label }
          end
          div(class: "ss-buttons") do
            button(class: "ss-btn ss-mute", "data-action": "click->triptych--mixer#toggleMute",
                   "data-stem-id": @stem.id.to_s) { "M" }
            button(class: "ss-btn ss-solo", "data-action": "click->triptych--mixer#toggleSolo",
                   "data-stem-id": @stem.id.to_s) { "S" }
          end
          if @stem.sparse
            span(class: "ss-sparse-badge", title: "Sparse stem — auto-muted when silent") { "auto" }
          end
        end
      end

      private

      def fader_value
        gain = @stem.default_gain || 1.0
        (gain * 100).to_i
      end

      def gain_label
        gain = @stem.default_gain || 1.0
        "#{(gain * 100).to_i}%"
      end
    end
  end
end
