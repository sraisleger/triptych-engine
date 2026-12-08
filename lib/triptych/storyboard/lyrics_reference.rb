# frozen_string_literal: true

module Triptych
  module Storyboard
    # Read-only lyric reference for the storyboard editor. This intentionally
    # does not persist Lyrics::Document trees; it exposes ordered sections and
    # lines for rail display, timing fallback, and explicit prompt injection.
    class LyricsReference
      HEADER_REGEX = /\A\s*\[([^\]]+)\]\s*\z/

      attr_reader :song_key, :sections, :path

      def self.for(song_key)
        path = Triptych::Radio::SongKey.lyrics_path(song_key)
        return nil unless path

        new(song_key:, path:)
      end

      def initialize(song_key:, path:)
        @song_key = song_key.to_s
        @path = Pathname.new(path)
        @sections = parse_sections
      end

      def lines
        sections.flat_map { |section| section["lines"] }
      end

      def themes
        sections.map { |section| section["label"] }.compact.uniq
      end

      private

      def parse_sections
        text = path.read.sub(/\A---\s*\n.*?\n---\s*\n/m, "")
        parsed = []
        current = nil
        auto_verse = 0

        text.each_line do |raw|
          line = raw.strip
          if (match = line.match(HEADER_REGEX))
            current = { "label" => match[1], "lines" => [] }
            parsed << current
          elsif line.present?
            unless current
              auto_verse += 1
              current = { "label" => "Verse #{auto_verse}", "lines" => [] }
              parsed << current
            end
            current["lines"] << {
              "ordinal" => parsed.sum { |s| s["lines"].size },
              "section" => current["label"],
              "text" => line
            }
          end
        end

        parsed.reject { |section| section["lines"].empty? }
      end
    end
  end
end
