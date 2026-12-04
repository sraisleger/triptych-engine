# frozen_string_literal: true

Triptych::SchemaBridge.ensure_models!

module Triptych
  module Radio
    # A radio break — callsign spot, DJ intro/outro, narrative talk-short or
    # parody commercial — anchored to a SONG (or floating) and optionally
    # scoped to a channel (spec v0.3 §Break model).
    #
    #   frmt      → kind: callsign | dj_intro | dj_outro | talk_short | commercial
    #   status    → draft | approved | retired   (only approved airs — rule 6)
    #   parent_id → lane id (channel-scoped) | nil (shared across channels)
    #   content   → script text (plain)
    #   data      → song_key, placement, asset_path, duration_sec, source,
    #               persona_id, wr_scene_id, model, prompt_preset
    class Break < ::Obj
      KINDS = %w[callsign dj_intro dj_outro talk_short commercial].freeze
      STATUSES = %w[draft approved retired].freeze
      PLACEMENTS = %w[before after floating].freeze

      data_attr :song_key
      data_attr :asset_path
      data_attr :duration_sec
      data_attr :source, default: "hand"
      data_attr :persona_id
      data_attr :wr_scene_id
      data_attr :model
      data_attr :prompt_preset

      scope :approved, -> { active.where(status: "approved") }
      scope :of_kind, ->(kind) { active.where(frmt: kind.to_s) }
      scope :for_song, ->(key) { active.where("json_extract(data, '$.song_key') = ?", key.to_s) }
      scope :floating, -> { active.where("json_extract(data, '$.placement') = ?", "floating") }
      scope :channel_scoped, ->(lane_id) { active.where(parent_id: lane_id.to_s) }
      scope :shared, -> { active.where(parent_id: [nil, ""]) }

      validate :kind_in_vocabulary
      validate :status_in_vocabulary
      validate :placement_in_vocabulary

      def kind
        frmt
      end

      def placement
        read_data("placement") || "floating"
      end

      def placement=(val)
        write_data("placement", val.to_s)
      end

      def approved?
        status == "approved"
      end

      def lane
        Triptych::Playlists::Lane.find_by(id: parent_id) if parent_id.present?
      end

      def voiced?
        asset_path.present?
      end

      # Public URL for browser playback — assets live under public/.
      def stream_url
        return nil unless asset_path.present?

        path = asset_path.to_s.sub(%r{\Apublic/}, "")
        "/" + path.split("/").map { |seg| ERB::Util.url_encode(seg) }.join("/")
      end

      private

      def kind_in_vocabulary
        errors.add(:base, "kind must be one of #{KINDS.join(', ')}") unless KINDS.include?(frmt)
      end

      def status_in_vocabulary
        self.status = "draft" if status.blank?
        errors.add(:base, "status must be one of #{STATUSES.join(', ')}") unless STATUSES.include?(status)
      end

      def placement_in_vocabulary
        errors.add(:base, "placement must be one of #{PLACEMENTS.join(', ')}") unless PLACEMENTS.include?(placement)
      end
    end
  end
end
