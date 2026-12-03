# frozen_string_literal: true

Triptych::SchemaBridge.ensure_models!

module Triptych
  module Production
    # Per-Take artifact record inside a `WorkflowRun` (TAP-032):
    # tracks `.RPP` path, rendered master path, QC metrics, and step traces.
    class WorkflowRunItem < ::Obj
      data_attr :take_id, default: nil
      data_attr :work_id, default: nil
      data_attr :rpp_path, default: nil
      data_attr :render_path, default: nil
      data_attr :qc, default: {}
      data_attr :step_traces, default: []
      data_attr :error_message, default: nil

      before_validation :ensure_item_defaults

      private

      def ensure_item_defaults
        self.frmt ||= "run_item"
        self.status ||= "queued"
        self.group_id ||= parent_id
      end
    end
  end
end
