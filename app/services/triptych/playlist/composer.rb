module Triptych
  module Playlist
    class Composer
      TARGET_DURATION = 6  # seconds, matches SEGMENT_TARGET_SECONDS in Segmenter

      attr_reader :session

      def initialize(session:)
        @session = session
      end

      def call
        segments = build_segment_list
        build_m3u8(segments)
      end

      private

      def build_segment_list
        splices = (session.splice_log || []).map { |s| s.with_indifferent_access rescue s }
        list = []

        if splices.empty?
          # No splices — just use current take
          append_take_segments(list, session.current_take, 0)
        else
          # Build playlist from splice history
          # Phase 1: original take up to first splice
          first_splice = splices.first
          original_take = Triptych::Take.find_by(id: first_splice["from_take_id"]) || session.current_take
          splice_segment = first_splice["segment_index"] || 0
          append_take_segments(list, original_take, 0, upto: splice_segment)

          # Phase 2+: each spliced take
          splices.each_with_index do |splice, idx|
            take = Triptych::Take.find_by(id: splice["to_take_id"])
            next unless take

            # Determine end segment: next splice's segment_index or nil (all segments)
            next_splice = splices[idx + 1]
            upto = next_splice ? (next_splice["segment_index"] || 0) : nil

            append_take_segments(list, take, 0, upto: upto)
          end
        end

        list
      end

      def append_take_segments(list, take, from_seq, upto: nil)
        return unless take

        segments = Triptych::Segment
          .where(take_id: take.id)
          .order(:sequence)
          .ready

        segments = segments.where("sequence >= ?", from_seq)
        segments = segments.where("sequence <= ?", upto) if upto

        segments.each do |seg|
          list << {
            virtual_seq: list.size,
            duration: seg.duration,
            url: segment_url(seg, list.size),
            take_id: take.id,
            actual_seq: seg.sequence
          }
        end
      end

      def build_m3u8(segments)
        lines = []
        lines << "#EXTM3U"
        lines << "#EXT-X-VERSION:7"
        lines << "#EXT-X-TARGETDURATION:#{target_duration(segments)}"
        lines << "#EXT-X-PLAYLIST-TYPE:EVENT"
        lines << "#EXT-X-MEDIA-SEQUENCE:0"
        lines << "#EXT-X-MAP:URI=\"#{init_url}\""

        segments.each do |seg|
          duration = seg[:duration] || 6.0
          lines << "#EXTINF:#{duration.round(3)},"
          lines << seg[:url]
        end

        if session.closed? || complete?(segments)
          lines << "#EXT-X-ENDLIST"
        end

        lines.join("\n") + "\n"
      end

      # A playlist without #EXT-X-ENDLIST is treated as a live stream by players.
      # hls.js then starts at the live edge (total duration minus
      # liveSyncDurationCount * targetDuration) instead of the beginning, and
      # stalls at the end polling for segments that will never arrive.
      # The playlist is complete once the final take has been fully segmented.
      def complete?(segments)
        return false if segments.empty?

        last_take = Triptych::Take.find_by(id: segments.last[:take_id])
        last_take&.segment_status == "ready"
      end

      def target_duration(segments)
        max_dur = segments.map { |s| s[:duration] || 6.0 }.max || TARGET_DURATION
        max_dur.ceil
      end

      def init_url
        "#{base_url}/init.mp4"
      end

      def segment_url(seg, virtual_seq)
        take_id = seg.is_a?(Hash) ? seg[:take_id] : seg.take_id
        actual_seq = seg.is_a?(Hash) ? seg[:actual_seq] : seg.sequence
        "#{base_url}/seg/#{virtual_seq}?take_id=#{take_id}&actual_seq=#{actual_seq}"
      end

      def base_url
        "/trip/sessions/#{session.id}/stream"
      end
    end
  end
end
