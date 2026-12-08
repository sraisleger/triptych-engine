# frozen_string_literal: true

module Triptych
  module Storyboard
    # Projection — a Board projected onto its soundtrack lane's CURRENT order.
    # Never stored: lane reshuffles reorder the projection, and absolute times
    # are always computed from song-relative frame times, never persisted.
    class Projection
      Segment = Struct.new(:song_key, :scene, :item, :frames, :offset_ms, :duration_ms, keyword_init: true)
      FrameRef = Struct.new(:frame, :plate, :in_ms, :out_ms, :abs_in_ms, :abs_out_ms, keyword_init: true)

      def self.call(board:)
        new(board:).call
      end

      def initialize(board:)
        @board = board
      end

      def call
        segments = []
        cursor = 0
        items.each do |item|
          song_key = Triptych::Radio::SongKey.for(item)
          scene = @board.scene_for(song_key)
          duration = duration_for(item)
          approved = scene ? scene.frames.approved.select { |f| f.in_ms && f.out_ms }.sort_by(&:in_ms) : []
          frames = approved.map do |f|
            FrameRef.new(
              frame: f, plate: f.active_plate,
              in_ms: f.in_ms, out_ms: f.out_ms,
              abs_in_ms: cursor + f.in_ms, abs_out_ms: cursor + f.out_ms
            )
          end
          segments << Segment.new(song_key:, scene:, item:, frames:, offset_ms: cursor, duration_ms: duration)
          cursor += duration if duration
        end
        { segments:, total_ms: cursor.positive? ? cursor : nil }
      end

      private

      def items
        @board.lane ? @board.lane.items : []
      end

      def duration_for(item)
        sec = item.live_profile&.source_meta.to_h["duration_sec"] || item.snapshot["duration_sec"]
        sec && (sec.to_f * 1000).round
      end
    end
  end
end
