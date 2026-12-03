# frozen_string_literal: true

module Triptych
  # Executes a Canary or Batch `Production::WorkflowRun` on `:reaper_bridge` (TAP-032).
  class WorkflowBatchJob < ApplicationJob
    queue_as :reaper_bridge

    def perform(workflow_run_id:, instance: "default", force_overwrite: false, bridge: nil)
      run = Triptych::Production::WorkflowRun.active.find_by(id: workflow_run_id)
      return unless run

      workflow = run.workflow
      return unless workflow

      if run.run_kind == "batch"
        Triptych::Production::Governance.check_canary_gate!(workflow)
      end

      run.update!(status: "running")
      resolved_bridge = bridge || Triptych::Adapters::Daw.bridge(instance: instance.to_sym)
      runner = Triptych::Production::RecipeRunner.new(bridge: resolved_bridge, workflow_slug: workflow.slug)
      recipe = workflow.to_recipe

      passed = 0
      failed = 0

      Array(run.take_ids).each_with_index do |tid, idx|
        take = Triptych::Take.find_by(id: tid)
        item = Triptych::Production::WorkflowRunItem.create!(
          parent_id: run.id,
          group_id: run.id,
          seq: idx,
          name: take ? "Take ##{take.id}" : "Take #{tid}",
          take_id: tid.to_s,
          work_id: take&.work_id&.to_s,
          status: "running"
        )

        unless take
          item.update!(status: "failed", error_message: "Take #{tid} not found")
          failed += 1
          next
        end

        res = runner.run!(recipe, take: take, force_overwrite: force_overwrite, last_run_at: workflow.updated_at)
        if res[:ok]
          item.update!(
            status: "succeeded",
            rpp_path: res[:rpp_path],
            render_path: res[:render_path],
            qc: res[:qc] || {},
            step_traces: res[:step_traces] || []
          )
          passed += 1
        else
          item.update!(
            status: "failed",
            rpp_path: res[:rpp_path],
            step_traces: res[:step_traces] || [],
            error_message: res[:error]
          )
          failed += 1
        end
      end

      if run.run_kind == "canary" && failed.zero? && passed.positive?
        workflow.update!(canary_status: "passed", canary_take_id: run.take_ids.first.to_s)
      end

      run.update!(
        status: failed.zero? ? "succeeded" : "failed",
        summary: { "passed" => passed, "failed" => failed, "total" => passed + failed }
      )
      run
    end
  end
end
