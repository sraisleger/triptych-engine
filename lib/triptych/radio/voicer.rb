# frozen_string_literal: true

require "digest"
require "fileutils"
require "open3"
require "pathname"
require "tempfile"

module Triptych
  module Radio
    # Renders an approved break's script through the voice seam and attaches
    # the resulting MP3 to the break obj. Files live under public/audio/breaks
    # because the player already serves public assets directly.
    class Voicer
      ASSET_DIR = "public/audio/breaks"
      HEYGEN_PCM_RATE = 44_100

      class << self
        attr_accessor :duration_prober
      end

      def initialize(brk, client: nil, root: nil)
        @brk = brk
        @client = client
        @root = root
      end

      def voice!
        raise Triptych::Error, "only approved breaks can be voiced" unless brk.approved?
        raise Triptych::Error, "break script is blank" if brk.content.to_s.strip.empty?

        spec = voice_spec
        requested_format = output_format_for(spec[:model])
        audio = Triptych::Adapters::Voice.speech(
          input: brk.content,
          model: spec[:model],
          voice: spec[:voice],
          speed: spec[:speed],
          response_format: requested_format,
          client: client
        )
        mp3 = requested_format == "pcm" ? pcm_to_mp3(audio) : audio
        validate_audio!(mp3)

        relative_path = write_asset(mp3)
        duration = probe_duration(app_root.join(relative_path)) || estimated_duration
        new_data = brk.data_hash.merge(
          "asset_path" => relative_path,
          "duration_sec" => duration,
          "voice_model" => spec[:model],
          "voice_id" => spec[:voice],
          "voice_response_format" => requested_format,
          "voice_stale" => false,
          "voiced_at" => Time.current.iso8601
        )
        new_data.delete("stale_asset_path")
        brk[:data] = new_data
        brk.save!
        brk
      end

      def voice_spec
        profile = Triptych::Radio::Writers.voice_profile_for(persona_id: brk.persona_id, lane: brk.lane)
        model = profile["tts_model"].presence || Triptych::Adapters::Voice::DEFAULT_MODEL
        {
          model: model,
          voice: profile["voice_id"].presence || Triptych::Adapters::Voice.default_voice_for(model),
          speed: profile["speed"].presence || profile["speech_rate"].presence
        }.compact
      end

      private

      attr_reader :brk, :client

      def app_root
        @root || (defined?(::Rails) && ::Rails.respond_to?(:root) ? ::Rails.root : Pathname.new(Dir.pwd))
      end

      # Fish's dev-free variants return MP3 directly. HeyGen's verified free
      # endpoint returns PCM only; normalize it here so downstream scheduling
      # and browser playback only ever see MP3 assets.
      def output_format_for(model)
        model.to_s.start_with?("heygen/") ? "pcm" : "mp3"
      end

      def validate_audio!(bytes)
        if bytes.nil? || bytes.bytesize < 100
          raise Triptych::Error, "voice provider returned no audio bytes"
        end
      end

      def write_asset(bytes)
        dir = app_root.join(ASSET_DIR)
        FileUtils.mkdir_p(dir)
        digest = Digest::SHA256.hexdigest("#{brk.id}:#{brk.content}:#{Time.current.to_f}")[0, 10]
        filename = "#{Time.current.strftime('%Y%m%d%H%M%S')}-break-#{brk.id}-#{digest}.mp3"
        path = dir.join(filename)
        File.binwrite(path, bytes)
        "#{ASSET_DIR}/#{filename}"
      end

      def pcm_to_mp3(bytes)
        Tempfile.create(["triptych-voice", ".pcm"]) do |input|
          Tempfile.create(["triptych-voice", ".mp3"]) do |output|
            input.binmode
            input.write(bytes)
            input.flush
            cmd = [
              "ffmpeg", "-y", "-v", "error",
              "-f", "s16le", "-ar", HEYGEN_PCM_RATE.to_s, "-ac", "1",
              "-i", input.path,
              "-codec:a", "libmp3lame", "-q:a", "4",
              output.path
            ]
            err, status = Open3.capture2e(*cmd)
            raise Triptych::Error, "ffmpeg PCM conversion failed: #{err.to_s.lines.last.to_s.strip}" unless status.success?

            return File.binread(output.path)
          end
        end
      rescue Errno::ENOENT
        raise Triptych::Error, "ffmpeg is required to convert PCM voice output"
      end

      def probe_duration(path)
        return self.class.duration_prober.call(path) if self.class.duration_prober

        out, status = Open3.capture2e(
          "ffprobe", "-v", "error", "-show_entries", "format=duration",
          "-of", "default=noprint_wrappers=1:nokey=1", path.to_s
        )
        return nil unless status.success?

        duration = out.to_f
        duration.positive? ? duration.round(2) : nil
      rescue StandardError
        nil
      end

      # Last-resort estimate for offline tests or exotic codecs. Speech is
      # usually ~2.5 words/sec; the value is overwritten by ffprobe whenever
      # real audio is available.
      def estimated_duration
        words = brk.content.to_s.scan(/\S+/).size
        [(words / 2.5), 1.0].max.round(2)
      end
    end
  end
end
