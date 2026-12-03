# frozen_string_literal: true

Triptych::SchemaBridge.ensure_models!

module Triptych
  module Production
    # Canary or Batch execution run of a `Production::Workflow` (TAP-032).
    class WorkflowRun < ::Obj
      data_attr :run_kind, default: "canary" # canary | batch
      data_attr :take_ids, default: []
      data_attr :summary, default: {}

      before_validation :ensure_run_defaults

      def workflow
        Workflow.active.find_by(id: parent_id)
      end

      def items
        WorkflowRunItem.active.where(parent_id: id).ordered
      end

      private

      def ensure_run_defaults
        self.frmt = run_kind.to_s
        self.status ||= "queued"
        self.group_id ||= parent_id
      end
    end
  end
end
