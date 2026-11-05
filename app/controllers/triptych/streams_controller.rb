module Triptych
  class StreamsController < ApplicationController
    # GET /trip/sessions/:id/stream/playlist.m3u8
    def playlist
      session = Triptych::Session.find(params[:id])
      m3u8 = Triptych::Playlist::Composer.new(session: session).call

      response.headers["Content-Type"] = "application/vnd.apple.mpegurl"
      response.headers["Cache-Control"] = "no-cache, no-store, must-revalidate"
      render plain: m3u8
    end

    # GET /trip/sessions/:id/stream/init.mp4
    def init
      session = Triptych::Session.find(params[:id])
      take = resolve_take(session) || session.current_take
      return head :conflict unless take

      segmenter = Triptych::Render::Segmenter.new(take: take, mode: session.stream_mode.to_sym)

      return head :not_found unless File.exist?(segmenter.init_segment_path)

      send_file segmenter.init_segment_path,
        type: "video/mp4",
        disposition: "inline",
        range: true
    end

    # GET /trip/sessions/:id/stream/seg/:sequence
    def segment
      session = Triptych::Session.find(params[:id])
      sequence = params[:sequence].to_i

      # Resolve take from query params (multi-take playlist) or fallback to current_take
      take = resolve_take(session) || session.current_take
      return head :conflict unless take

      # Use actual_seq if provided (from playlist URL), otherwise use the route sequence
      actual_seq = params[:actual_seq] ? params[:actual_seq].to_i : sequence

      segmenter = Triptych::Render::Segmenter.new(take: take, mode: session.stream_mode.to_sym)
      path = segmenter.segment_path(actual_seq)

      return head :not_found unless File.exist?(path)

      # Update last_used_at for LRU
      seg = Triptych::Segment.find_by(take_id: take.id, sequence: actual_seq)
      seg&.update!(last_used_at: Time.current)

      send_file path,
        type: "video/iso.segment",
        disposition: "inline",
        range: true
    end

    private

    def resolve_take(session)
      take_id = params[:take_id]
      return nil unless take_id
      Triptych::Take.find_by(id: take_id)
    end
  end
end
