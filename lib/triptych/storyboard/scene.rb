# frozen_string_literal: true

Triptych::SchemaBridge.ensure_models!

module Triptych
  module Storyboard
    # One song's chapter within one realm. Scenes are lookup cards, not an
    # ordered narrative; order is always a projection of the soundtrack.
    #
    #   frmt      → "scene"
    #   parent_id → board id
    #   data      → song_key, intertitle, motif, motif_tags, elsewhere,
    #               anchors, transition, motion_note, lyric_influence,
    #               timing_snapshot
    class Scene < ::Obj
      LYRIC_INFLUENCES = Board::LYRIC_INFLUENCES.freeze

      data_attr :song_key
      data_attr :intertitle
      data_attr :motif
      data_attr :motif_tags, default: []
      data_attr :elsewhere
      data_attr :anchors, default: []
      data_attr :transition
      data_attr :motion_note
      data_attr :lyric_influence
      data_attr :timing_snapshot, default: {}
      data_attr :intertitle_in_ms
      data_attr :intertitle_out_ms

      validate :song_key_present
      validate :lyric_influence_in_vocabulary

      scope :for_song, ->(key) { active.where("json_extract(data, '$.song_key') = ?", key.to_s) }

      # Capture the timing provenance the scene's frames were placed against.
      # Called when structure is drafted and when a frame is approved.
      def capture_timing_snapshot!(timing)
        return if timing.nil?

        self.timing_snapshot = {
          "quality" => timing.quality,
          "duration_ms" => timing.duration_ms,
          "stage_versions" => timing.stage_versions,
          "audio_profile_id" => timing.source["audio_profile_id"],
          "captured_at" => Time.current.iso8601
        }
        save!
      end

      # True when re-profiling has changed the underlying data since the
      # snapshot was captured. The editor surfaces this as "timing changed —
      # review"; approved frames are never moved silently.
      def timing_changed?(timing)
        return false if timing.nil? || timing_snapshot.blank?

        stored = timing_snapshot["stage_versions"].to_h
        current = timing.stage_versions.to_h
        return false if stored.empty? && current.empty?

        stored != current || timing_snapshot["audio_profile_id"] != timing.source["audio_profile_id"]
      end

      def board

        Board.find_by(id: parent_id) if parent_id.present?
      end

      def frames
        Frame.active.where(parent_id: id).ordered
      end

      def effective_lyric_influence
        lyric_influence.presence || board&.effective_lyric_influence || "off"
      end

      private

      def song_key_present
        errors.add(:base, "song_key is required") if song_key.blank?
      end

      def lyric_influence_in_vocabulary
        return if lyric_influence.blank?
        return if LYRIC_INFLUENCES.include?(lyric_influence)

        errors.add(:base, "lyric_influence must be one of #{LYRIC_INFLUENCES.join(', ')}")
      end
    end
  end
end
