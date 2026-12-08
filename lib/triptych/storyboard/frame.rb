# frozen_string_literal: true

Triptych::SchemaBridge.ensure_models!

module Triptych
  module Storyboard
    # A timed visual slot within a Scene. Times are song-relative integer
    # milliseconds. Snap metadata records the structural anchor used to derive
    # those times; milliseconds are rendition-specific resolution/cache data.
    #
    #   frmt      → still | title_card | clip
    #   status    → draft | approved | retired
    #   parent_id → scene id
    #   data      → in_ms, out_ms, transition, motion, snap, caption,
    #               intertitle_in_ms, intertitle_out_ms, active_plate_id
    class Frame < ::Obj
      KINDS = %w[still title_card clip].freeze
      STATUSES = %w[draft approved retired].freeze

      data_attr :in_ms
      data_attr :out_ms
      data_attr :transition
      data_attr :motion
      data_attr :snap, default: {}
      data_attr :caption
      data_attr :intertitle_in_ms
      data_attr :intertitle_out_ms
      data_attr :active_plate_id

      validate :kind_in_vocabulary
      validate :status_in_vocabulary
      validate :timing_is_coherent

      scope :approved, -> { active.where(status: "approved") }
      scope :draft, -> { active.where(status: "draft") }
      scope :of_kind, ->(kind) { active.where(frmt: kind.to_s) }

      def scene
        Scene.find_by(id: parent_id) if parent_id.present?
      end

      def plates
        Plate.active.where(parent_id: id).ordered
      end

      def active_plate
        Plate.active.find_by(id: active_plate_id) if active_plate_id.present?
      end

      def activate_plate!(plate)
        raise ArgumentError, "plate does not belong to frame" unless plate.parent_id == id

        attrs = { active_plate_id: plate.id }
        attrs[:status] = "draft" if approved?
        update!(attrs)
      end

      def approve!
        update!(status: "approved")
      end

      def approved? = status == "approved"

      def duration_ms
        return nil if in_ms.nil? || out_ms.nil?
        out_ms.to_i - in_ms.to_i
      end

      private

      def kind_in_vocabulary
        self.frmt = "still" if frmt.blank?
        errors.add(:base, "kind must be one of #{KINDS.join(', ')}") unless KINDS.include?(frmt)
      end

      def status_in_vocabulary
        self.status = "draft" if status.blank?
        errors.add(:base, "status must be one of #{STATUSES.join(', ')}") unless STATUSES.include?(status)
      end

      def timing_is_coherent
        return if in_ms.nil? || out_ms.nil?
        return if out_ms.to_i > in_ms.to_i

        errors.add(:base, "out_ms must be greater than in_ms")
      end
    end
  end
end
