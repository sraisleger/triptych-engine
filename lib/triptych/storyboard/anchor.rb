# frozen_string_literal: true

Triptych::SchemaBridge.ensure_models!

module Triptych
  module Storyboard
    # A recurring realm element injected into image prompts so separate scenes
    # still feel like one place.
    #
    #   frmt      → motif | figure | object | place | thread
    #   parent_id → board id
    #   data      → locked, prompt_fragment, palette_position, key_art_ref
    class Anchor < ::Obj
      KINDS = %w[motif figure object place thread].freeze

      data_attr :locked, default: true
      data_attr :prompt_fragment
      data_attr :palette_position
      data_attr :key_art_ref

      validate :kind_in_vocabulary

      scope :of_kind, ->(kind) { active.where(frmt: kind.to_s) }

      def kind = frmt

      def board
        Board.find_by(id: parent_id) if parent_id.present?
      end

      private

      def kind_in_vocabulary
        errors.add(:base, "kind must be one of #{KINDS.join(', ')}") unless KINDS.include?(frmt)
      end
    end
  end
end
