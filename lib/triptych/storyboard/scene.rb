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

      validate :song_key_present
      validate :lyric_influence_in_vocabulary

      scope :for_song, ->(key) { active.where("json_extract(data, '$.song_key') = ?", key.to_s) }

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
