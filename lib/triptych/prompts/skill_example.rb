# frozen_string_literal: true

Triptych::SchemaBridge.ensure_models!

module Triptych
  module Prompts
    # Keeper output observation backing `SkillMemory`, bridged onto `objs`.
    class SkillExample < ::Obj
      data_attr :value, default: nil
      data_attr :control_values, default: {}
      data_attr :asset_ref, default: nil
    end
  end
end
