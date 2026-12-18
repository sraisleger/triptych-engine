# frozen_string_literal: true

require "fileutils"
require "pathname"

module Triptych
  # Non-destructive audio editor (/trip/audio_editor). Sources are immutable
  # audio files; clips are in/out references into a source; sequences are
  # ordered clip lists; renders are ffmpeg jobs whose output is ALWAYS a new
  # file registered as a new source. Nothing here ever overwrites or deletes
  # an audio file on disk.
  module AudioEditor
    SOURCE_DIR = "public/audio/editor/sources"
    RENDER_DIR = "public/audio/editor/renders"
    ALLOWED_EXTENSIONS = %w[.mp3 .wav .flac .ogg .m4a .aac .aif .aiff .opus].freeze
    FORMATS = %w[mp3 wav flac].freeze
    MAX_UPLOAD_BYTES = 300 * 1024 * 1024
    MIN_FREE_BYTES = 256 * 1024 * 1024

    class << self
      attr_writer :root
    end

    module_function

    def root
      return Pathname(@root) if @root

      if defined?(::Rails) && ::Rails.respond_to?(:root) && ::Rails.root
        Pathname(::Rails.root)
      else
        Pathname(Dir.pwd)
      end
    end

    def resolve(path)
      p = Pathname(path.to_s)
      (p.absolute? ? p : root.join(p)).cleanpath
    end

    # Collision-proof filename: never reuses an existing name.
    def unique_path(dir, base, ext)
      FileUtils.mkdir_p(dir)
      slug = base.to_s.unicode_normalize(:nfkd).gsub(/[^a-zA-Z0-9\-_]+/, "-").gsub(/\A-+|-+\z/, "")[0, 60]
      slug = "audio" if slug.empty?
      stamp = Time.now.strftime("%Y%m%d%H%M%S")
      loop do
        candidate = Pathname(dir).join("#{slug}-#{stamp}-#{SecureRandom.hex(3)}#{ext}")
        return candidate unless candidate.exist?
      end
    end
  end
end
