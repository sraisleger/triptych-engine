# frozen_string_literal: true

Triptych::SchemaBridge.ensure_models!

module Triptych
  module Prompts
    # Named combination of control values + optional slot defaults bridged onto `objs`.
    class Preset < ::Obj
      data_attr :control_values, default: {}
      data_attr :slot_values, default: {}
      data_attr :tags, default: []

      def domain
        frmt.presence || "general"
      end

      def domain=(val)
        self.frmt = val.to_s
      end

      def apply_to(builder)
        builder.slots(slot_values) if slot_values.is_a?(Hash) && slot_values.any?
        builder.with_controls(control_values) if control_values.is_a?(Hash)
        builder
      end

      def to_export_hash
        {
          "name" => name,
          "domain" => domain,
          "description" => description,
          "control_values" => control_values,
          "slot_values" => slot_values,
          "tags" => tags
        }
      end
    end
  end
end
