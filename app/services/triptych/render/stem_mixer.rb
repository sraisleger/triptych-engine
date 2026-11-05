require "open3"
require "digest"
require "fileutils"

module Triptych
  module Render
    class StemMixer
      include Triptych::FfmpegHelper

      MIX_DIR = Rails.root.join("storage", "triptych", "stem_mixes").to_s
      AAC_BITRATE = "256k"
      AAC_SAMPLE_RATE = 48000
      MAX_STEMS = 8

      attr_reader :take, :stems, :gains, :in_time, :out_time, :result

      def initialize(take:, stems:, gains: {}, in_time: nil, out_time: nil)
        @take = take
        @stems = stems.first(MAX_STEMS)
        @gains = gains
        @in_time = in_time
        @out_time = out_time
        @result = nil
      end

      def call
        return { error: "no stems provided" } if stems.empty?
        return { error: "stems missing files" } unless stems.all? { |s| s.file_path && File.exist?(s.file_path) }

        FileUtils.mkdir_p(mix_dir)

        # Content-addressed cache key
        recipe = recipe_digest
        cached = Triptych::Segment.find_by(recipe_digest: recipe)
        if cached && cached.path && File.exist?(cached.path)
          @result = { path: cached.path, cached: true, segment: cached }
          return @result
        end

        # Build ffmpeg command
        output_path = mix_path(recipe)
        cmd = build_ffmpeg_command(output_path)

        stdout, status = capture_ffmpeg(cmd)

        unless status.success?
          return { error: "ffmpeg failed: #{stdout}" }
        end

        # Create or update segment record
        segment = Triptych::Segment.find_or_initialize_by(recipe_digest: recipe)
        segment.update!(
          take_id: take.id,
          sequence: 0,
          path: output_path,
          duration: segment_duration,
          byte_size: File.size(output_path),
          last_used_at: Time.current
        )

        @result = { path: output_path, cached: false, segment: segment }
      rescue => e
        { error: e.message }
      end

      def recipe_digest
        components = stems.map do |s|
          "#{s.id}:#{s.role}:#{gains[s.id.to_s] || gains[s.id] || s.default_gain || 1.0}"
        end
        components << "in:#{@in_time}"
        components << "out:#{@out_time}"
        Digest::SHA256.hexdigest(components.join("|"))
      end

      def mix_dir
        File.join(MIX_DIR, take.id.to_s)
      end

      def mix_path(recipe)
        File.join(mix_dir, "#{recipe}.m4s")
      end

      def segment_duration
        return @out_time - @in_time if @in_time && @out_time
        @out_time || @in_time || take.duration_seconds || 30.0
      end

      private

      def build_ffmpeg_command(output_path)
        inputs = []
        filter_parts = []
        mix_labels = []

        # Seek parameters
        in_time = @in_time || 0
        duration = segment_duration

        stems.each_with_index do |stem, i|
          gain = gains[stem.id.to_s] || gains[stem.id] || stem.default_gain || 1.0

          inputs << "-ss"
          inputs << in_time.to_s
          inputs << "-i"
          inputs << stem.file_path

          # Build per-stem filter chain
          stem_filter = "[#{i}:a]atrim=duration=#{duration.round(3)},asetpts=PTS-STARTPTS"

          # Apply gain
          if gain != 1.0
            stem_filter += ",volume=#{gain}"
          end

          # Sparse-stem auto-mute (Exp 7)
          if stem.sparse && stem.active_regions.present?
            stem_filter += "," + build_auto_mute_filter(stem, in_time, duration)
          end

          stem_filter += "[s#{i}]"
          filter_parts << stem_filter
          mix_labels << "[s#{i}]"
        end

        # Build amix filter
        n = mix_labels.size
        filter_complex = filter_parts.join(";") + ";" + mix_labels.join + "amix=inputs=#{n}:duration=longest:normalize=0[out]"

        ["ffmpeg", "-y", "-loglevel", "error"] +
          inputs +
          ["-vn", "-filter_complex", filter_complex, "-map", "[out]"] +
          ["-c:a", "aac", "-b:a", AAC_BITRATE, "-ar", AAC_SAMPLE_RATE.to_s, "-ac", "2"] +
          ["-f", "mp4", "-movflags", "+frag_keyframe+empty_moov+default_base_moof", "-reset_timestamps", "1"] +
          [output_path]
      end

      def build_auto_mute_filter(stem, in_time, duration)
        # Build volume envelope from active_regions
        # active_regions is a JSON array of [start, end] pairs
        regions = stem.active_regions
        regions = JSON.parse(regions) if regions.is_a?(String)

        return "volume=0" if regions.empty?

        # Build a complex volume filter with 100ms ramps
        # For simplicity, build a series of volume changes
        # ffmpeg volume filter with eval=frame
        segments = []
        prev_end = in_time
        ramp = 0.1  # 100ms ramp

        regions.sort_by { |r| r[0] }.each do |region|
          start, end_t = region
          next if end_t <= in_time
          next if start >= in_time + duration

          start = [start, in_time].max
          end_t = [end_t, in_time + duration].min

          # Mute before active region
          if start > prev_end
            segments << { t: prev_end - in_time, vol: 0.0 }
            segments << { t: start - in_time - ramp, vol: 0.0 }
          end

          # Ramp up
          segments << { t: start - in_time, vol: 1.0 }

          # Active region
          segments << { t: end_t - in_time, vol: 1.0 }

          # Ramp down
          segments << { t: end_t - in_time + ramp, vol: 0.0 }

          prev_end = end_t + ramp
        end

        # After last region, mute
        if prev_end < in_time + duration
          segments << { t: prev_end - in_time, vol: 0.0 }
        end

        # Build eval expression for volume filter
        # Use between(t, start, end) * volume pattern
        expr_parts = segments.map do |seg|
          "if(between(t,#{seg[:t].round(3)},#{(seg[:t] + 999).round(3)}),#{seg[:vol]},"
        end
        expr = expr_parts.join + "0.0" + ")" * segments.size

        "volume='#{expr}':eval=frame"
      end

      class << self
        def mix(take:, stems:, gains: {}, in_time: nil, out_time: nil)
          new(take:, stems:, gains:, in_time:, out_time:).call
        end

        # Split-track mode: vocal bus + instrument bus
        def split_track_mix(take:, vocal_gain: 1.0, instrument_gain: 1.0, in_time: nil, out_time: nil)
          vocal_stems = take.stems.vocals.to_a
          instrument_stems = take.stems.instrument.to_a

          return { error: "no vocal stems" } if vocal_stems.empty?
          return { error: "no instrument stems" } if instrument_stems.empty?

          all_stems = vocal_stems + instrument_stems
          gains = {}
          vocal_stems.each { |s| gains[s.id] = vocal_gain }
          instrument_stems.each { |s| gains[s.id] = instrument_gain }

          new(take:, stems: all_stems, gains:, in_time:, out_time:).call
        end

        # Multitrack mode: up to 8 stems with individual gains
        def multitrack_mix(take:, gains: {}, in_time: nil, out_time: nil)
          stems = take.stems.order(:role).limit(MAX_STEMS).to_a
          return { error: "no stems available" } if stems.empty?

          new(take:, stems:, gains:, in_time:, out_time:).call
        end
      end
    end
  end
end
