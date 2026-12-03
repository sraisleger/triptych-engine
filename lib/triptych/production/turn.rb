# frozen_string_literal: true

Triptych::SchemaBridge.ensure_models!

module Triptych
  module Production
    # Single conversation/execution turn inside a `Production::Session`,
    # bridged onto VAMP's `objs` table (`parent_id` + `group_id` = session.id).
    class Turn < ::Obj
      ROLES = %w[user assistant system_diff].freeze
      STATUSES = %w[queued running succeeded failed].freeze

      data_attr :reaper_diff_before, default: {}
      data_attr :tool_calls, default: []
      data_attr :model_slug, default: nil
      data_attr :error_message, default: nil
      data_attr :undo_label, default: nil
      data_attr :duration_ms, default: nil

      before_validation :ensure_turn_defaults

      def role
        frmt.presence || "user"
      end

      def role=(val)
        self.frmt = val.to_s
      end

      def session
        Session.active.find_by(id: parent_id)
      end

      private

      def ensure_turn_defaults
        self.frmt = "user" unless ROLES.include?(frmt)
        self.status = "succeeded" unless STATUSES.include?(status)
        self.group_id ||= parent_id
      end
    end
  end
end
