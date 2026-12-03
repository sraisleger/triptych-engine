# frozen_string_literal: true

module Triptych
  module Playlists
    # A single playlist lane in the parallel arranger (`objs` table, STI).
    # Items are child objs (parent_id → lane) ordered by `seq`.
    # Lanes are independent playlists — the "parallel" in the arranger is
    # lanes sharing the screen and the candidate pool, not a schema link.
    class Lane < ::Obj
      data_attr :color, default: nil
      data_attr :notes, default: nil

      scope :arranged, -> { active.ordered }

      def items
        Triptych::Playlists::Item.active.where(parent_id: id).ordered
      end

      def add_item!(file_path:, audio_profile_id: nil, snapshot: {})
        max_seq = Triptych::Playlists::Item.active.where(parent_id: id).maximum(:seq) || 0
        Triptych::Playlists::Item.create!(
          parent_id: id,
          seq: max_seq + 1,
          name: snapshot["title"].presence || File.basename(file_path.to_s, ".*"),
          data: {
            "file_path" => file_path,
            "audio_profile_id" => audio_profile_id,
            "snapshot" => snapshot
          }
        )
      end

      # Normalize seq to 1..n in current order — called after moves/removals.
      def resequence!
        items.each_with_index do |item, idx|
          item.update!(seq: idx + 1) unless item.seq == idx + 1
        end
      end

      def total_duration
        items.sum { |i| i.snapshot["duration_sec"].to_f }
      end
    end
  end
end
