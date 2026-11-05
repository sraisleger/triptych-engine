require "open3"
require "digest"
require "fileutils"

module Triptych
  module Render
    class BridgeRenderer
      include Triptych::FfmpegHelper

      BRIDGE_DIR = Rails.root.join("storage", "triptych", "bridges").to_s
      AAC_BITRATE = "256k"
      AAC_SAMPLE_RATE = 48000

      attr_reader :seam, :result

      def initialize(seam:)
        @seam = seam
        @result = nil
      end

      def call
        return { error: "seam already rendered" } if seam.bridge_path && File.exist?(seam.bridge_path)

        from_section = seam.from_section
        to_section = seam.to_section
        from_take = from_section.take
        to_take = to_section.take

        return { error: "missing from master" } unless from_take.master_path && File.exist?(from_take.master_path)
        return { error: "missing to master" } unless to_take.master_path && File.exist?(to_take.master_path)

        FileUtils.mkdir_p(bridge_dir)

        strategy = seam.bridge_strategy || "crossfade"
        path = bridge_path

        case strategy
        when "hard_cut"
          render_hard_cut(from_take, to_take, from_section, to_section, path)
        when "tempo_bridge"
          render_tempo_bridge(from_take, to_take, from_section, to_section, path)
        else
          render_crossfade(from_take, to_take, from_section, to_section, path)
        end

        if File.exist?(path) && File.size(path) > 0
          seam.update!(bridge_path: path)
          { path: path, error: nil }
        else
          { path: nil, error: "bridge render produced no output" }
        end
      rescue => e
        { path: nil, error: e.message }
      end

      def bridge_dir
        File.join(BRIDGE_DIR, seam.id.to_s)
      end

      def bridge_path
        File.join(bridge_dir, "bridge.m4s")
      end

      private

      def render_hard_cut(from_take, to_take, from_section, to_section, path)
        # Simple concatenation: last 2s of from + first 2s of to
        from_end = from_section.end_time
        to_start = to_section.start_time + (seam.offset_ms / 1000.0)
        half = 2.0

        from_in = [from_end - half, 0].max
        to_dur = half

        cmd = [
          "ffmpeg", "-y", "-loglevel", "error",
          "-ss", from_in.to_s, "-i", from_take.master_path,
          "-ss", to_start.to_s, "-i", to_take.master_path,
          "-vn",
          "-filter_complex",
          "[0:a]atrim=duration=#{half}[a0];[1:a]atrim=duration=#{to_dur}[a1];[a0][a1]concat=n=2:v=0:a=1[out]",
          "-map", "[out]",
          "-c:a", "aac", "-b:a", AAC_BITRATE, "-ar", AAC_SAMPLE_RATE.to_s, "-ac", "2",
          "-f", "mp4",
          "-movflags", "+frag_keyframe+empty_moov+default_base_moof",
          "-reset_timestamps", "1",
          path
        ]

        stdout, status = capture_ffmpeg(cmd)
        Rails.logger.error("BridgeRenderer hard_cut: #{stdout}") unless status.success?
      end

      def render_crossfade(from_take, to_take, from_section, to_section, path)
        xfade_ms = seam.crossfade_ms || 320
        xfade_sec = xfade_ms / 1000.0
        center = seam.center_crossfade
        offset_sec = seam.offset_ms / 1000.0

        # Take 3s from each side of the boundary, crossfade in the middle
        half = 3.0
        from_end = from_section.end_time
        to_start = to_section.start_time + offset_sec

        from_in = [from_end - half, 0].max
        to_in = [to_start, 0].max

        # Position crossfade at center of the segment
        xfade_pos = center ? half : half - (xfade_sec / 2)

        cmd = [
          "ffmpeg", "-y", "-loglevel", "error",
          "-ss", from_in.to_s, "-i", from_take.master_path,
          "-ss", to_in.to_s, "-i", to_take.master_path,
          "-vn",
          "-filter_complex",
          "[0:a]atrim=duration=#{half + xfade_sec}[a0];" \
          "[1:a]atrim=duration=#{half}[a1];" \
          "[a0][a1]acrossfade=d=#{xfade_sec}:c1=tri:c2=tri[out]",
          "-map", "[out]",
          "-c:a", "aac", "-b:a", AAC_BITRATE, "-ar", AAC_SAMPLE_RATE.to_s, "-ac", "2",
          "-f", "mp4",
          "-movflags", "+frag_keyframe+empty_moov+default_base_moof",
          "-reset_timestamps", "1",
          path
        ]

        stdout, status = capture_ffmpeg(cmd)
        Rails.logger.error("BridgeRenderer crossfade: #{stdout}") unless status.success?
      end

      def render_tempo_bridge(from_take, to_take, from_section, to_section, path)
        from_bpm = from_take.bpm.to_f
        to_bpm = to_take.bpm.to_f
        offset_sec = seam.offset_ms / 1000.0

        half = 3.0
        from_end = from_section.end_time
        to_start = to_section.start_time + offset_sec

        from_in = [from_end - half, 0].max
        to_in = [to_start, 0].max

        return { path: nil, error: "invalid BPM for tempo bridge" } if from_bpm.nil? || from_bpm.zero?

        # Use rubberband to tempo-shift take B from A's BPM to B's native BPM
        tempo_ratio = to_bpm / from_bpm

        cmd = [
          "ffmpeg", "-y", "-loglevel", "error",
          "-ss", from_in.to_s, "-i", from_take.master_path,
          "-ss", to_in.to_s, "-i", to_take.master_path,
          "-vn",
          "-filter_complex",
          "[0:a]atrim=duration=#{half}[a0];" \
          "[1:a]rubberband=tempo=#{tempo_ratio},atrim=duration=#{half}[a1];" \
          "[a0][a1]acrossfade=d=0.5:c1=tri:c2=tri[out]",
          "-map", "[out]",
          "-c:a", "aac", "-b:a", AAC_BITRATE, "-ar", AAC_SAMPLE_RATE.to_s, "-ac", "2",
          "-f", "mp4",
          "-movflags", "+frag_keyframe+empty_moov+default_base_moof",
          "-reset_timestamps", "1",
          path
        ]

        stdout, status = capture_ffmpeg(cmd)
        Rails.logger.error("BridgeRenderer tempo_bridge: #{stdout}") unless status.success?
      end

      class << self
        def render(seam)
          new(seam:).call
        end
      end
    end
  end
end
