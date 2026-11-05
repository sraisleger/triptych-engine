module Triptych
  module Playlist
    # Flat album VOD playlist across tracks (spec §5.4): for each album track
    # in order, resolve the active variant's take (VariantResolver fallback
    # chain) and append its ready segments; virtual_seq continues across
    # tracks so the client sees one continuous playlist. Segment and init URLs
    # point at the incumbent session stream endpoints — StreamsController
    # serves them unchanged (segments carry take_id + actual_seq params; init
    # accepts take_id too).
    #
    # Take seams carry #EXT-X-DISCONTINUITY + a per-take #EXT-X-MAP: v2 renders
    # each take with its own decode timeline (tfdt restarts at 0 — verified
    # 2026-10-12 via scripts/compare_init_segments.rb) and its own init
    # (decoder-relevant boxes byte-identical across takes; only moov/udta
    # metadata differs), so a flat concat must reset the timeline at every
    # seam or MSE rejects non-monotonic decode times. The map's take_id also
    # covers the "track goes flat" case where consecutive tracks resolve to
    # the same take (its sequence restarts — also a seam).
    class AlbumComposer
      TARGET_DURATION = 6

      attr_reader :session, :album, :variant

      def initialize(session:)
        @session = session
        @album = session.album
        @variant = session.album_variant
      end

      def call
        build_m3u8(build_segment_list)
      end

      # Per-track placement in the flat playlist: start/duration in playlist
      # time (sums of READY segment durations), plus honest resolution status
      # so the client can render track strip + fallback badges. A track whose
      # resolved take is still rendering has duration 0 and grows on playlist
      # refresh as pumps complete.
      def track_map
        start = 0.0
        previous_take_id = nil
        album.tracks_ordered.includes(:work).map do |track|
          resolution = Triptych::Albums::VariantResolver.resolve(
            track: track, variant: variant, previous_take_id: previous_take_id
          )
          take = resolution.take
          duration = take ? ready_duration(take) : 0.0
          entry = {
            position: track.position,
            work_id: track.work_id,
            work_title: track.work.title,
            work_slug: track.work.slug,
            take_id: take&.id,
            start: start.round(3),
            duration: duration.round(3),
            segment_ready: take ? take.segment_status == "ready" : false,
            status: resolution.status,
            reason: resolution.reason
          }
          start += duration
          previous_take_id = take&.id
          entry
        end
      end

      # ENDLIST once the final track's resolved take is fully segmented —
      # mirrors incumbent Composer#complete? (without it, hls.js treats the
      # playlist as live and stalls at the end polling for segments).
      def complete?
        last = resolutions.reverse_each.lazy.map(&:take).find(&:itself)
        last&.segment_status == "ready"
      end

      private

      def resolutions
        return to_enum(:resolutions) unless block_given?
        previous_take_id = nil
        album.tracks_ordered.each do |track|
          resolution = Triptych::Albums::VariantResolver.resolve(
            track: track, variant: variant, previous_take_id: previous_take_id
          )
          yield resolution
          previous_take_id = resolution.take&.id
        end
      end

      def build_segment_list
        list = []
        resolutions.each do |resolution|
          append_take_segments(list, resolution.take)
        end
        list
      end

      def append_take_segments(list, take)
        return unless take
        Triptych::Segment.where(take_id: take.id).order(:sequence).ready.each do |seg|
          list << {
            virtual_seq: list.size,
            duration: seg.duration,
            url: segment_url(take, seg, list.size),
            take_id: take.id,
            actual_seq: seg.sequence
          }
        end
      end

      def ready_duration(take)
        Triptych::Segment.where(take_id: take.id).ready.sum(:duration).to_f
      end

      def build_m3u8(segments)
        lines = []
        lines << "#EXTM3U"
        lines << "#EXT-X-VERSION:7"
        lines << "#EXT-X-TARGETDURATION:#{target_duration(segments)}"
        lines << "#EXT-X-PLAYLIST-TYPE:EVENT"
        lines << "#EXT-X-MEDIA-SEQUENCE:0"

        mapped_take_id = nil
        previous = nil
        segments.each do |seg|
          if boundary?(previous, seg)
            lines << "#EXT-X-DISCONTINUITY"
            mapped_take_id = nil
          end
          if seg[:take_id] != mapped_take_id
            lines << %(#EXT-X-MAP:URI="#{base_url}/init.mp4?take_id=#{seg[:take_id]}")
            mapped_take_id = seg[:take_id]
          end
          lines << "#EXTINF:#{(seg[:duration] || 6.0).round(3)},"
          lines << seg[:url]
          previous = seg
        end

        lines << "#EXT-X-ENDLIST" if complete?
        lines.join("\n") + "\n"
      end

      # Take seam: a new resolved take, or the same take restarting its
      # sequence (adjacent tracks that "went flat" onto the same take).
      def boundary?(previous, seg)
        return false unless previous
        seg[:take_id] != previous[:take_id] || seg[:actual_seq] <= previous[:actual_seq]
      end

      def target_duration(segments)
        (segments.map { |s| s[:duration] || 6.0 }.max || TARGET_DURATION).ceil
      end

      def segment_url(take, seg, virtual_seq)
        "#{base_url}/seg/#{virtual_seq}?take_id=#{take.id}&actual_seq=#{seg.sequence}"
      end

      def base_url
        "/trip/sessions/#{session.id}/stream"
      end
    end
  end
end
