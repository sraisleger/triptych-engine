require "open3"
require "digest"
require "fileutils"

module Triptych
  module Render
    class Segmenter
      include Triptych::FfmpegHelper

      SEGMENT_TARGET_SECONDS = 6.0
      INIT_SEGMENT_DURATION_SECONDS = 0.0
      AAC_SAMPLE_RATE = 48000
      AAC_BITRATE = "256k"
      SEGMENT_DIR = Rails.root.join("storage", "triptych", "segments").to_s
      # Bump when the render pipeline changes so Segment rows/files rendered by
      # an older pipeline are detected as stale and re-rendered.
      PIPELINE_VERSION = 2

      attr_reader :take, :mode, :segments

      def initialize(take:, mode: :masters)
        @take = take
        @mode = mode.to_s
        @segments = []
      end

      # True when the take has no usable up-to-date segments (none rendered,
      # rendered by an older pipeline, files evicted, or an incomplete set).
      def stale?
        # Masters can live on a removable cold-tier drive that may be
        # unmounted; without one there is nothing to re-render, so keep
        # serving whatever segment cache exists.
        return false if take.master_path.blank? || !File.exist?(take.master_path)

        !fresh?
      end

      def call
        return { error: "no master_path" } unless take.master_path.present?
        return { error: "master file missing" } unless File.exist?(take.master_path)

        FileUtils.mkdir_p(segment_dir)

        if mode == "masters"
          if fresh?
            @segments = Triptych::Segment.where(take_id: take.id).ready.order(:sequence).to_a
          else
            result = render_masters_single_pass
            return { init_path: nil, segments: [], count: 0, error: result[:error] } if result[:error]
          end
        else
          # Stem modes keep the legacy per-window render path.
          # Compute the segment grid
          grid = compute_grid

          # Render init segment
          init_path = render_init_segment
          return { init_path: nil, segments: [], count: 0, error: "init segment failed" } unless init_path

          # Render each segment
          grid.each_with_index do |(start_time, end_time), i|
            seg = render_segment(start_time, end_time, i)
            @segments << seg if seg
          end
        end

        take.update!(segment_status: "ready")

        {
          init_path: init_segment_path,
          segments: @segments,
          count: @segments.size,
          error: nil
        }
      rescue => e
        take.update!(segment_status: "failed") if take.persisted?
        { init_path: nil, segments: [], count: 0, error: e.message }
      end

      def segment_dir
        File.join(SEGMENT_DIR, take.med_entry_id.to_s, mode)
      end

      def init_segment_path
        File.join(segment_dir, "init.mp4")
      end

      def segment_path(sequence)
        File.join(segment_dir, "seg_#{sequence}.m4s")
      end

      private

      def compute_grid
        duration = take.duration_seconds || ffmpeg_duration
        boundaries = [0.0]

        # Add section boundaries
        if take.sections.any?
          take.sections.ordered.each do |s|
            boundaries << s.start_time.to_f
            boundaries << s.end_time.to_f
          end
        end

        # Add bar boundaries from beat times
        beat_times = extract_beat_times
        if beat_times.any?
          bar_every = take.beats_per_bar || 4  # beats per bar
          beat_times.each_slice(bar_every) do |bar_beats|
            boundaries << bar_beats.first if bar_beats.first && bar_beats.first > 0
          end
        end

        boundaries << duration
        boundaries = boundaries.sort.uniq.reject { |b| b < 0 || b > duration }

        # Build segments by merging close boundaries and enforcing target duration
        build_segments(boundaries, duration)
      end

      def build_segments(boundaries, duration)
        segments = []
        i = 0

        while i < boundaries.length - 1
          start = boundaries[i]
          seg_end = start + SEGMENT_TARGET_SECONDS

          # Find the best end boundary: the one closest to target but not exceeding by too much
          best_end = boundaries[i + 1]
          (i + 1...boundaries.length).each do |j|
            b = boundaries[j]
            break if b > start + SEGMENT_TARGET_SECONDS * 2  # don't make segments too long
            if b <= seg_end
              best_end = b  # prefer boundary at or before target
            elsif (b - seg_end).abs < (best_end - seg_end).abs
              best_end = b
            end
          end

          # Ensure minimum segment duration (at least 1s)
          best_end = [best_end, start + 1.0].max
          best_end = [best_end, duration].min

          segments << [start.round(3), best_end.round(3)]
          i = boundaries.index(best_end) || (i + 1)
        end

        segments
      end

      def extract_beat_times
        return [] unless take.transient_map_path && File.exist?(take.transient_map_path)
        data = JSON.parse(File.read(take.transient_map_path))
        data["beat_times"] || []
      rescue
        []
      end

      def ffmpeg_duration
        return take.duration_seconds.to_f if take.duration_seconds
        stdout, _ = Open3.capture2e(
          "ffprobe", "-v", "quiet", "-show_entries", "format=duration",
          "-of", "csv=p=0", take.master_path
        )
        stdout.strip.to_f
      end

      def render_init_segment
        path = init_segment_path
        return path if File.exist?(path) && File.size(path) > 0

        cmd = [
          "ffmpeg", "-y", "-loglevel", "error",
          "-i", take.master_path,
          "-vn",
          "-c:a", "aac", "-b:a", AAC_BITRATE, "-ar", AAC_SAMPLE_RATE.to_s, "-ac", "2",
          "-f", "mp4",
          "-movflags", "+frag_keyframe+empty_moov+default_base_moof",
          "-frames:a", "1",
          path
        ]

        stdout, status = capture_ffmpeg(cmd)
        unless status.success?
          Rails.logger.error("Triptych Segmenter: init failed: #{stdout}")
          return nil
        end
        path
      end

      def render_segment(start_time, end_time, sequence)
        duration = (end_time - start_time).round(3)
        path = segment_path(sequence)
        digest = recipe_digest(start_time, end_time)

        # Check cache — if segment exists and digest matches, skip
        existing = Triptych::Segment.find_by(recipe_digest: digest)
        if existing&.ready? && File.exist?(existing.path)
          existing.update!(last_used_at: Time.current)
          return existing
        end

        # Render segment based on mode
        case mode
        when "masters"
          cmd = build_masters_cmd(start_time, duration, path)
          stdout, status = capture_ffmpeg(cmd)
          unless status.success?
            Rails.logger.error("Triptych Segmenter: seg #{sequence} failed: #{stdout}")
            return nil
          end
          strip_init_boxes(path)
          patch_tfdt(path, start_time)
        when "split_track"
          result = StemMixer.split_track_mix(
            take: take, in_time: start_time, out_time: start_time + duration
          )
          if result[:error]
            Rails.logger.warn "Triptych Segmenter: split_track fallback to masters for seg #{sequence}: #{result[:error]}"
            cmd = build_masters_cmd(start_time, duration, path)
            stdout, status = capture_ffmpeg(cmd)
            unless status.success?
              Rails.logger.error("Triptych Segmenter: seg #{sequence} failed: #{stdout}")
              return nil
            end
            strip_init_boxes(path)
            patch_tfdt(path, start_time)
          else
            FileUtils.cp(result[:path], path) unless result[:path] == path
          end
        when "multitrack"
          result = StemMixer.multitrack_mix(
            take: take, in_time: start_time, out_time: start_time + duration
          )
          if result[:error]
            Rails.logger.warn "Triptych Segmenter: multitrack fallback to masters for seg #{sequence}: #{result[:error]}"
            cmd = build_masters_cmd(start_time, duration, path)
            stdout, status = capture_ffmpeg(cmd)
            unless status.success?
              Rails.logger.error("Triptych Segmenter: seg #{sequence} failed: #{stdout}")
              return nil
            end
            strip_init_boxes(path)
            patch_tfdt(path, start_time)
          else
            FileUtils.cp(result[:path], path) unless result[:path] == path
          end
        else
          raise "unknown stream mode: #{mode}"
        end

        byte_size = File.size(path)

        segment = Triptych::Segment.find_or_initialize_by(recipe_digest: digest)
        segment.update!(
          take_id: take.id,
          sequence: sequence,
          start_time: start_time,
          duration: duration,
          path: path,
          byte_size: byte_size,
          state: "ready",
          last_used_at: Time.current
        )

        segment
      end

      def recipe_digest(start_time, end_time)
        Digest::SHA256.hexdigest(
          "#{take.id}|#{mode}|v#{PIPELINE_VERSION}|#{start_time}|#{end_time}|#{take.master_path}"
        )
      end

      # A take is fresh when its init exists, its ready Segment rows all match
      # the current pipeline's digests (with files present) and cover the take,
      # and the take is marked ready. Digests embed PIPELINE_VERSION, so rows
      # from the old per-window pipeline are detected as stale automatically.
      def fresh?
        return false unless File.exist?(init_segment_path) && File.size(init_segment_path) > 0

        segs = Triptych::Segment.where(take_id: take.id).ready.order(:sequence).to_a
        return false if segs.empty?
        return false unless segs.all? do |s|
          File.exist?(s.path) && s.recipe_digest == recipe_digest(s.start_time, s.start_time + s.duration)
        end

        expected = take.duration_seconds.to_f
        if expected > 0
          total = segs.sum(&:duration).to_f
          return false if total < expected - 2.0
        end

        take.segment_status == "ready"
      end

      # Render the whole take in ONE ffmpeg pass using the HLS fMP4 muxer.
      #
      # The legacy path re-encoded each ~6s window independently, which baked a
      # fresh AAC encoder-delay frame into every segment start (~21ms of
      # near-silence at every boundary — heard as periodic drops in playback)
      # and required hand-patching tfdt / stripping boxes. A single-pass encode
      # shares one init segment (priming handled once via the edit list) and a
      # continuous tfdt timeline, so boundaries are gapless by construction.
      def render_masters_single_pass
        manifest = File.join(segment_dir, "render.m3u8")
        FileUtils.rm_f(manifest)
        FileUtils.rm_f(init_segment_path)

        cmd = [
          "ffmpeg", "-y", "-loglevel", "error",
          "-i", take.master_path,
          "-vn",
          "-c:a", "aac", "-b:a", AAC_BITRATE, "-ar", AAC_SAMPLE_RATE.to_s, "-ac", "2",
          "-f", "hls",
          "-hls_segment_type", "fmp4",
          "-hls_time", SEGMENT_TARGET_SECONDS.to_s,
          "-hls_list_size", "0",
          "-hls_playlist_type", "vod",
          # Must be relative — ffmpeg 4.4 resolves it against the manifest/
          # segment directory; absolute paths fail to open.
          "-hls_fmp4_init_filename", "init.mp4",
          "-hls_segment_filename", File.join(segment_dir, "seg_%d.m4s"),
          manifest
        ]

        stdout, status = capture_ffmpeg(cmd)
        return { error: "masters render failed: #{stdout}" } unless status.success?
        return { error: "masters render produced no playlist" } unless File.exist?(manifest)

        durations = File.readlines(manifest).grep(/^#EXTINF:/).map { |l| l[/#EXTINF:([\d.]+)/, 1].to_f }
        FileUtils.rm_f(manifest)
        return { error: "masters render produced no segments" } if durations.empty?

        # The muxer can emit a tiny trailing segment when the tail doesn't fill
        # a window. Fragments carry continuous timestamps, so appending the
        # tail file to the previous segment is byte-safe.
        if durations.size > 1 && durations.last < 1.0
          tail = segment_path(durations.size - 1)
          prev = segment_path(durations.size - 2)
          if File.exist?(tail)
            File.open(prev, "ab") { |f| f.write(File.binread(tail)) }
            FileUtils.rm_f(tail)
          end
          durations[durations.size - 2] += durations.last
          durations.pop
        end

        # Drop leftover segment files from prior (longer) renders, then
        # replace stale rows. Files for 0..n-1 were just overwritten.
        Dir.glob(File.join(segment_dir, "seg_*.m4s")).each do |path|
          seq = File.basename(path)[/\d+/].to_i
          FileUtils.rm_f(path) if seq >= durations.size
        end
        Triptych::Segment.where(take_id: take.id).destroy_all

        start_time = 0.0
        @segments = durations.each_with_index.map do |dur, i|
          end_time = start_time + dur
          segment = Triptych::Segment.find_or_initialize_by(recipe_digest: recipe_digest(start_time, end_time))
          segment.update!(
            take_id: take.id,
            sequence: i,
            start_time: start_time,
            duration: dur,
            path: segment_path(i),
            byte_size: File.size(segment_path(i)),
            state: "ready",
            last_used_at: Time.current
          )
          start_time = end_time
          segment
        end

        { segments: @segments, error: nil }
      end

      def build_masters_cmd(start_time, duration, path)
        [
          "ffmpeg", "-y", "-loglevel", "error",
          "-ss", start_time.to_s,
          "-i", take.master_path,
          "-vn",
          "-t", duration.to_s,
          "-c:a", "aac", "-b:a", AAC_BITRATE, "-ar", AAC_SAMPLE_RATE.to_s, "-ac", "2",
          "-f", "mp4",
          "-movflags", "+frag_keyframe+empty_moov+default_base_moof",
          path
        ]
      end

      # Strip ftyp+moov boxes from a fragmented MP4 segment file,
      # leaving only moof+mdat boxes (proper HLS media segment format).
      # The init segment provides ftyp+moov via #EXT-X-MAP.
      def strip_init_boxes(path)
        data = File.binread(path)
        offset = 0
        keep_offset = nil

        while offset < data.bytesize
          box_size = data[offset, 4].unpack1("N")
          break if box_size.nil? || box_size == 0
          box_type = data[offset + 4, 4]

          if box_type == "moof"
            keep_offset = offset
            break
          end

          # Skip ftyp, moov, and any other pre-moof boxes
          offset += box_size
        end

        return unless keep_offset && keep_offset > 0

        File.binwrite(path, data[keep_offset..])
      end

      # Patch the tfdt (track fragment decode time) box in a segment file
      # to set the correct baseMediaDecodeTime. ffmpeg with +empty_moov always
      # sets this to 0 regardless of -output_ts_offset or -copyts, so we must
      # patch it manually for hls.js to build a correct timeline.
      def patch_tfdt(path, start_time)
        data = File.binread(path)
        tfdt_offset = find_tfdt_offset(data)
        return unless tfdt_offset

        version = data[tfdt_offset + 8].unpack1("C")
        decode_time = (start_time * AAC_SAMPLE_RATE).to_i

        patched = data.dup
        if version == 0
          patched[tfdt_offset + 12, 4] = [decode_time].pack("N")
        else
          patched[tfdt_offset + 12, 8] = [decode_time].pack("Q>")
        end

        File.binwrite(path, patched)
      end

      # Find the offset of the tfdt box inside moof > traf > tfdt
      def find_tfdt_offset(data)
        offset = 0
        while offset + 8 <= data.bytesize
          box_size = data[offset, 4].unpack1("N")
          box_type = data[offset + 4, 4]
          break if box_size.nil? || box_size == 0
          return nil if offset + box_size > data.bytesize

          if box_type == "moof"
            moof_end = offset + box_size
            inner = offset + 8
            while inner + 8 <= moof_end
              inner_size = data[inner, 4].unpack1("N")
              inner_type = data[inner + 4, 4]
              break if inner_size.nil? || inner_size == 0
              return nil if inner + inner_size > moof_end

              if inner_type == "traf"
                traf_end = inner + inner_size
                tinner = inner + 8
                while tinner + 8 <= traf_end
                  tinner_size = data[tinner, 4].unpack1("N")
                  tinner_type = data[tinner + 4, 4]
                  break if tinner_size.nil? || tinner_size == 0
                  return nil if tinner + tinner_size > traf_end

                  return tinner if tinner_type == "tfdt"
                  tinner += tinner_size
                end
              end
              inner += inner_size
            end
          end
          offset += box_size
        end
        nil
      end
    end
  end
end
