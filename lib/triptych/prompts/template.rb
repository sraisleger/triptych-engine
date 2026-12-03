# frozen_string_literal: true

Triptych::SchemaBridge.ensure_models!

module Triptych
  module Prompts
    # Reusable prompt blueprint bridged onto VAMP's `objs` table.
    class Template < ::Obj
      data_attr :active_controls, default: {}
      data_attr :slots, default: []
      data_attr :target_tool, default: nil

      def domain
        frmt.presence || "general"
      end

      def domain=(val)
        self.frmt = val.to_s
      end

      def render(slot_values: {}, control_overrides: {}, include_skill_memory: true)
        b = Prompts.builder.template(self).slots(slot_values).with_controls(control_overrides)
        b.with_skill_memory if include_skill_memory
        b.build
      end
    end
  end
end
