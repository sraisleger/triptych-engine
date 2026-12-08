# frozen_string_literal: true

require "erb"

Triptych::SchemaBridge.ensure_models!

module Triptych
  module Storyboard
    # One image candidate in a Frame's stack. Generated imagery remains inert
    # until the Frame is approved; activating a different plate invalidates
    # Frame approval by design.
    #
    #   frmt      → generated | uploaded | stub | reference
    #   status    → pending | ready | failed
    #   parent_id → frame id
    #   data      → file_path, thumb_path, prompt, negative_prompt, model,
    #               seed, aspect, prediction_id, lyric_influence,
    #               lyric_lines_used, derived_from_plate_id, generation_meta
    class Plate < ::Obj
      KINDS = %w[generated uploaded stub reference].freeze
      STATUSES = %w[pending ready failed].freeze

      data_attr :file_path
      data_attr :thumb_path
      data_attr :width
      data_attr :height
      data_attr :prompt
      data_attr :negative_prompt
      data_attr :model
      data_attr :seed
      data_attr :aspect
      data_attr :prediction_id
      data_attr :lyric_influence, default: "off"
      data_attr :lyric_lines_used, default: []
      data_attr :derived_from_plate_id
      data_attr :generation_meta, default: {}

      validate :kind_in_vocabulary
      validate :status_in_vocabulary

      scope :ready, -> { active.where(status: "ready") }
      scope :pending, -> { active.where(status: "pending") }
      scope :of_kind, ->(kind) { active.where(frmt: kind.to_s) }

      def frame
        Frame.find_by(id: parent_id) if parent_id.present?
      end

      def activate!
        frame&.activate_plate!(self)
      end

      def ready? = status == "ready"

      def thumb_url
        return nil unless thumb_path.present?

        path = thumb_path.to_s.sub(%r{\Apublic/}, "")
        "/" + path.split("/").map { |seg| ERB::Util.url_encode(seg) }.join("/")
      end

      def thumb_url_or_stream
        thumb_url || stream_url
      end

      def stream_url
        return nil unless file_path.present?

        path = file_path.to_s.sub(%r{\Apublic/}, "")
        "/" + path.split("/").map { |seg| ERB::Util.url_encode(seg) }.join("/")
      end

      private

      def kind_in_vocabulary
        errors.add(:base, "kind must be one of #{KINDS.join(', ')}") unless KINDS.include?(frmt)
      end

      def status_in_vocabulary
        self.status = "ready" if status.blank?
        errors.add(:base, "status must be one of #{STATUSES.join(', ')}") unless STATUSES.include?(status)
      end
    end
  end
end
