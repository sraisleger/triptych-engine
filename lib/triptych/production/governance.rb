# frozen_string_literal: true

module Triptych
  module Production
    # Batch replay guardrails backed by Leashed stage/gate conventions (TAP-031):
    #   1. Mandatory 1-song Canary Gate before full library batch fan-out
    #   2. Never overwrite an .RPP that has manual edits (mtime > last_run_at)
    #   3. Bounded parameter drift (max_adjust_db <= 3.0) on agent checkpoints
    module Governance
      class GuardrailError < Triptych::Error; end

      MAX_AGENT_DRIFT_DB = 3.0

      module_function

      def check_canary_gate!(workflow)
        return true if workflow.canary_approved?

        raise GuardrailError,
              "Canary Gate blocked: workflow '#{workflow.slug}' must complete and approve a 1-song Canary Run before batch replay."
      end

      def check_rpp_overwrite!(rpp_path, last_run_at: nil, force_overwrite: false)
        return true if force_overwrite || rpp_path.blank? || !File.exist?(rpp_path)

        if last_run_at && File.mtime(rpp_path) > last_run_at
          raise GuardrailError,
                "Overwrite blocked: '#{rpp_path}' was manually edited after last automated run. Pass force_overwrite: true to override."
        end
        true
      end

      def check_agent_drift!(step)
        drift = step["max_adjust_db"].to_f
        if drift > MAX_AGENT_DRIFT_DB
          raise GuardrailError,
                "Agent drift #{drift} dB exceeds Leashed guardrail ceiling (#{MAX_AGENT_DRIFT_DB} dB)."
        end
        true
      end
    end
  end
end
