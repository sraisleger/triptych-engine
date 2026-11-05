module Triptych
  class SegmentPumpJob < ApplicationJob
    queue_as :default

    LOOKAHEAD_SEGMENTS = 3

    def perform(session_id, from_sequence = 0)
      session = Triptych::Session.find(session_id)
      return unless session.live?

      take = session.current_take
      return unless take

      segmenter = Triptych::Render::Segmenter.new(take: take, mode: session.stream_mode.to_sym)

      # Render if missing, incomplete, or produced by an older pipeline.
      # segmenter#call is idempotent and skips fresh takes.
      if segmenter.stale?
        result = segmenter.call
        return if result[:error]
      end

      existing = Triptych::Segment.where(take_id: take.id).ready.order(:sequence)
      max_sequence = existing.maximum(:sequence) || -1

      # Ensure we have LOOKAHEAD_SEGMENTS beyond from_sequence
      target_sequence = from_sequence + LOOKAHEAD_SEGMENTS

      if max_sequence < target_sequence
        # Need more segments — re-run segmenter (it's idempotent)
        segmenter.call
        existing = Triptych::Segment.where(take_id: take.id).ready.order(:sequence)
      end

      # Touch segments in lookahead window for LRU
      existing.where("sequence >= ?", from_sequence).limit(LOOKAHEAD_SEGMENTS + 2).each do |seg|
        seg.update!(last_used_at: Time.current)
      end

      # Run LRU eviction
      Triptych::Segment.evict_stale
      Triptych::Segment.enforce_ceiling!
    rescue ActiveRecord::RecordNotFound
      # Session deleted — nothing to do
    end
  end
end
