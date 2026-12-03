# frozen_string_literal: true

module Triptych
  module Panel
    # Embeddable PromptControls dial/preset panel shared across `/trip/prompts`,
    # `/trip/lyrics`, and `/trip/production`.
    class PromptDrawer < Triptych::ApplicationComponent
      def initialize(controls:, presets: [], active_values: {}, stimulus_controller: "triptych--prompt-studio", compact: false)
        @controls = Array(controls)
        @presets = Array(presets)
        @active_values = (active_values || {}).transform_keys(&:to_s)
        @stimulus_controller = stimulus_controller
        @compact = compact
      end

      def view_template
        div(class: class_names("cyc-prompt-drawer", "is-compact" => @compact)) do
          if @presets.any?
            div(class: "cyc-drawer-section") do
              div(class: "cyc-label") { "PRESETS" }
              div(class: "cyc-preset-pills") do
                @presets.each do |preset|
                  name = preset.respond_to?(:name) ? preset.name : preset[:name].to_s
                  vals = preset.respond_to?(:control_values) ? preset.control_values : (preset[:control_values] || {})
                  button(
                    type: "button",
                    class: "cyc-pill",
                    "data-action": "click->#{@stimulus_controller}#applyPreset",
                    "data-preset-name": name,
                    "data-preset-values": vals.to_json
                  ) { name }
                end
              end
            end
          end

          div(class: "cyc-drawer-section") do
            div(class: "cyc-label") { "PROMPT CONTROLS (#{@controls.size})" }
            div(class: "cyc-controls-list") do
              @controls.each { |ctrl| render_control(ctrl) }
            end
          end
        end
      end

      private

      def render_control(ctrl)
        val = @active_values.key?(ctrl.name) ? @active_values[ctrl.name] : ctrl.default_value

        div(class: "cyc-ctrl-row", "data-control-name": ctrl.name, "data-control-domain": ctrl.domain) do
          div(class: "cyc-ctrl-head") do
            span(class: "cyc-ctrl-name") { ctrl.name }
            span(class: "cyc-ctrl-val", "data-#{@stimulus_controller}-target": "valueBadge", "data-for-control": ctrl.name) { val.to_s }
          end
          div(class: "cyc-ctrl-desc") { ctrl.description } unless @compact

          case ctrl.type
          when :categorical
            select(
              class: "cyc-ctrl-select",
              name: "controls[#{ctrl.name}]",
              "data-#{@stimulus_controller}-target": "controlInput",
              "data-control-name": ctrl.name,
              "data-action": "change->#{@stimulus_controller}#controlChanged"
            ) do
              ctrl.categories.each do |cat|
                option(value: cat, selected: val.to_s == cat.to_s) { cat.tr("_", " ") }
              end
            end
          when :bipolar
            min_v = ctrl.scale.is_a?(Range) ? ctrl.scale.begin : -1.0
            max_v = ctrl.scale.is_a?(Range) ? ctrl.scale.end : 1.0
            input(
              type: "range",
              class: "cyc-ctrl-slider is-bipolar",
              name: "controls[#{ctrl.name}]",
              min: min_v,
              max: max_v,
              step: "0.1",
              value: val.to_s,
              "data-#{@stimulus_controller}-target": "controlInput",
              "data-control-name": ctrl.name,
              "data-action": "input->#{@stimulus_controller}#controlChanged"
            )
          else
            min_v = ctrl.scale.is_a?(Range) ? ctrl.scale.begin : 0
            max_v = ctrl.scale.is_a?(Range) ? ctrl.scale.end : 10
            input(
              type: "range",
              class: "cyc-ctrl-slider",
              name: "controls[#{ctrl.name}]",
              min: min_v,
              max: max_v,
              step: "1",
              value: val.to_s,
              "data-#{@stimulus_controller}-target": "controlInput",
              "data-control-name": ctrl.name,
              "data-action": "input->#{@stimulus_controller}#controlChanged"
            )
          end
        end
      end
    end
  end
end
