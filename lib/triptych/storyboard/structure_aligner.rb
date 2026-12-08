# frozen_string_literal: true

module Triptych
  module Storyboard
    # Fallback alignment for songs whose profiler data lacks measured line/
    # section times but which have lyric structure (LyricsReference). Lines
    # are distributed order-preservingly across the measured duration,
    # proportional to syllable-ish weight (character count proxy); sections
    # span their member lines. Everything produced here is quality
    # "estimated" and must never be presented as measurement.
    class StructureAligner
      MIN_LINE_MS = 900

      def self.call(lyrics:, duration_ms:, beats_ms: [])
        new(lyrics:, duration_ms:, beats_ms:).call
      end

      def initialize(lyrics:, duration_ms:, beats_ms: [])
        @lyrics = lyrics
        @duration_ms = duration_ms.to_i
        @beats_ms = Array(beats_ms)
      end

      def call
        return { "sections" => [], "lines" => [] } if @duration_ms <= 0 || @lyrics.nil?

        raw_lines = @lyrics.lines
        return { "sections" => [], "lines" => [] } if raw_lines.empty?

        weights = raw_lines.map { |l| weight_for(l["text"]) }
        total_weight = weights.sum.to_f
        usable = @duration_ms
        lines = []
        cursor = 0
        raw_lines.each_with_index do |line, idx|
          share = (weights[idx] / total_weight * usable).round
          share = [share, MIN_LINE_MS].max unless idx == raw_lines.size - 1
          start_ms = cursor
          end_ms = [cursor + share, @duration_ms].min
          end_ms = @duration_ms if idx == raw_lines.size - 1
          lines << {
            "ordinal" => idx,
            "section" => line["section"],
            "text" => line["text"],
            "start_ms" => start_ms,
            "end_ms" => [end_ms, start_ms].max,
            "estimated" => true
          }
          cursor = end_ms
        end

        sections = build_sections(lines)
        { "sections" => sections, "lines" => lines }
      end

      private

      def weight_for(text)
        # syllable-ish proxy: vowel groups, floored so short lines still weigh
        count = text.to_s.scan(/[aeiouy]+/i).size
        [count, 2].max
      end

      def build_sections(lines)
        grouped = []
        lines.each do |line|
          if grouped.last && grouped.last["label"] == line["section"]
            grouped.last["end_ms"] = line["end_ms"]
            grouped.last["line_count"] += 1
          else
            grouped << {
              "ordinal" => grouped.size,
              "label" => line["section"],
              "kind" => "estimated",
              "start_ms" => line["start_ms"],
              "end_ms" => line["end_ms"],
              "line_count" => 1,
              "estimated" => true
            }
          end
        end
        grouped
      end
    end
  end
end
