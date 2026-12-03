# frozen_string_literal: true

Triptych::SchemaBridge.ensure_models!

module Triptych
  module Production
    # Side-by-side Co-Pilot session bridged onto VAMP's `objs` table.
    # Tracks bound Work/Take, Scythe bridge instance, active PromptControls,
    # and `last_reaper_snapshot` for automatic human-edit diffing.
    class Session < ::Obj
      STATUSES = %w[active paused archived].freeze

      data_attr :scythe_instance, default: "default"
      data_attr :rpp_path, default: nil
      data_attr :tool_profile, default: "dsl_production"
      data_attr :prompt_preset_id, default: nil
      data_attr :model_slug, default: nil
      data_attr :last_reaper_snapshot, default: {}

      settings_attr :active_controls, default: {}

      before_validation :ensure_session_defaults

      def work_id
        owner_id.presence
      end

      def work_id=(val)
        self.owner_id = val&.to_s
      end

      def take_id
        loc_id.presence
      end

      def take_id=(val)
        self.loc_id = val&.to_s
      end

      def work
        return nil unless work_id && defined?(Triptych::Work)

        Triptych::Work.find_by(id: work_id)
      rescue StandardError
        nil
      end

      def take
        return nil unless take_id && defined?(Triptych::Take)

        Triptych::Take.find_by(id: take_id)
      rescue StandardError
        nil
      end

      def turns
        Turn.active.where(parent_id: id).ordered
      end

      def next_turn_seq
        (turns.maximum(:seq) || -1) + 1
      end

      private

      def ensure_session_defaults
        self.frmt ||= "copilot"
        self.status = "active" unless STATUSES.include?(status)
        self.name = "Co-Pilot Session" if name.blank?
      end
    end
  end
end
