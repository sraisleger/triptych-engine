module Triptych
  # Take-keyed segment render for album playback (spec §4.2: "Album code must
  # also pump any newly-resolved take"). SegmentPumpJob is session-coupled
  # (it renders session.current_take only), so album tracks beyond the
  # current one need this take-keyed twin. Mirrors SegmentPumpJob's body:
  # stale? check, idempotent render, LRU eviction, ceiling enforcement.
  class TakeRenderJob < ApplicationJob
    queue_as :default

    def perform(take_id, mode = "masters")
      take = Triptych::Take.find_by(id: take_id)
      return unless take

      segmenter = Triptych::Render::Segmenter.new(take: take, mode: mode.to_sym)
      return unless segmenter.stale?

      result = segmenter.call
      Rails.logger.warn "[Triptych::TakeRenderJob] render failed for take ##{take.id}: #{result[:error]}" if result[:error]

      Triptych::Segment.evict_stale
      Triptych::Segment.enforce_ceiling!
    end
  end
end
