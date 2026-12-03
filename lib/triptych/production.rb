# frozen_string_literal: true

module Triptych
  # Agentic DAW Production, Ear-Tuned Presets, Live REAPER Diffing & Co-Pilot
  # Studio (Phase 2 — TAP-020..024).
  module Production
    ROLES = %w[
      vocals backing_vocals drums bass guitar keys synth fx master send_fx general
    ].freeze

    module_function

    def presets_dir
      File.expand_path("../../../data/presets", __dir__)
    end

    def workflows_dir
      File.expand_path("../../../data/workflows", __dir__)
    end
  end
end
