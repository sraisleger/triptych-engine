require "json"
require "open3"
require "digest"

module Triptych
  module Ingest
    # Probes audio files via ffprobe: duration, format, sample rate,
    # bit depth, channels, and embedded tags (title/artist/album/bpm).
    #
    # Ported from vendor/MED/config/classifier.rb (probe_file + file_hash +
    # extract_bpm). MED's content-based type-guessing is intentionally
    # omitted — in the new CATALOG layout the folder position decides type.
    class Prober
      AUDIO_EXTS = %w[.wav .mp3 .flac .aiff .aac .m4a .ogg .opus].freeze

      def audio?(path)
        AUDIO_EXTS.include?(File.extname(path).downcase)
      end

      # Returns a hash of probe data, or { ok: false, error: ... }.
      def probe(path)
        cmd = [
          "ffprobe", "-v", "quiet", "-print_format", "json",
          "-show_format", "-show_streams", path
        ]

        stdout, stderr, status = Open3.capture3(*cmd)
        return { ok: false, error: stderr.strip } unless status.success?

        data = JSON.parse(stdout, symbolize_names: true)
        format_data = data[:format] || {}
        audio_stream = (data[:streams] || []).find { |s| s[:codec_type] == "audio" } || {}
        tags = format_data[:tags] || {}

        {
          ok: true,
          duration: format_data[:duration]&.to_f,
          format_name: format_data[:format_name],
          bit_rate: format_data[:bit_rate]&.to_i,
          title: tag(tags, :title),
          artist: tag(tags, :artist),
          album: tag(tags, :album),
          sample_rate: audio_stream[:sample_rate]&.to_i,
          bit_depth: audio_stream[:bits_per_sample]&.to_i&./(8),
          channels: audio_stream[:channels]&.to_i,
          codec: audio_stream[:codec_name],
          bpm: tag(tags, :bpm) || tag(tags, :TBPM) || tag(tags, :fBPM),
          key_signature: tag(tags, :key) || tag(tags, :initialkey) || tag(tags, :TKEY),
          tags: tags
        }
      rescue JSON::ParserError => e
        { ok: false, error: "JSON parse error: #{e.message}" }
      rescue StandardError => e
        { ok: false, error: e.message }
      end

      def file_hash(path)
        Digest::SHA256.file(path).hexdigest
      rescue StandardError
        nil
      end

      private

      def tag(tags, key)
        tags[key] || tags[key.to_s.upcase.to_sym] || tags[key.to_s]
      end
    end
  end
end
