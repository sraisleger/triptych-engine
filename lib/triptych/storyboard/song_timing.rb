# frozen_string_literal: true

module Triptych
  module Storyboard
    # Immutable-ish normalized timing value object. All public times are
    # integer song-relative milliseconds, regardless of profiler source units.
    class SongTiming
      QUALITIES = %w[measured estimated none].freeze

      attr_reader :duration_ms, :sections, :lines, :beats_ms, :coverage,
                  :quality, :stage_versions, :source, :delivery, :warnings

      def initialize(duration_ms:, sections:, lines:, beats_ms:, coverage:, quality:, stage_versions:, source:, delivery: {}, warnings: [])
        @duration_ms = duration_ms
        @sections = sections.freeze
        @lines = lines.freeze
        @beats_ms = beats_ms.freeze
        @coverage = coverage
        @quality = QUALITIES.include?(quality) ? quality : "none"
        @stage_versions = stage_versions.freeze
        @source = source.freeze
        @delivery = delivery.freeze
        @warnings = warnings.freeze
      end

      def measured? = quality == "measured"
      def estimated? = quality == "estimated"
      def none? = quality == "none"

      def low_coverage?
        coverage.present? && coverage.to_f < 0.6
      end

      # Snap targets for editor drag/snap, ordered by time. Each target is
      # ordinal-addressed so timing can be re-resolved against a different
      # rendition of the same song (ordinal is the portable truth; the
      # millisecond value is this rendition's resolution of it).
      def snap_targets
        targets = []
        sections.each do |sec|
          targets << { "ms" => sec["start_ms"], "kind" => "section", "ordinal" => sec["ordinal"], "edge" => "start", "label" => sec["label"] }
          targets << { "ms" => sec["end_ms"], "kind" => "section", "ordinal" => sec["ordinal"], "edge" => "end", "label" => sec["label"] }
        end
        lines.each do |line|
          targets << { "ms" => line["start_ms"], "kind" => "line", "ordinal" => line["ordinal"], "edge" => "start", "label" => line["text"].to_s[0, 40] }
        end
        beats_ms.each_with_index do |b, idx|
          targets << { "ms" => b, "kind" => "beat", "ordinal" => idx, "edge" => "start", "label" => nil }
        end
        targets.sort_by { |t| t["ms"] }
      end

      # Resolve a structural ordinal back to this rendition's milliseconds.
      # Returns nil when the ordinal does not exist here (renditions differ).
      def resolve_ordinal(kind, ordinal, edge: "start")
        case kind.to_s
        when "section"
          sec = sections.find { |s| s["ordinal"] == ordinal.to_i }
          sec && sec[edge == "end" ? "end_ms" : "start_ms"]
        when "line"
          line = lines.find { |l| l["ordinal"] == ordinal.to_i }
          line && line[edge == "end" ? "end_ms" : "start_ms"]
        when "beat"
          beats_ms[ordinal.to_i]
        end
      end

      def line_at(ms)
        lines.find { |l| ms >= l["start_ms"] && ms < l["end_ms"] }
      end

      def section_at(ms)
        sections.find { |sec| ms >= sec["start_ms"] && ms < sec["end_ms"] }
      end

      def to_h

        {
          "duration_ms" => duration_ms,
          "sections" => sections,
          "lines" => lines,
          "beats_ms" => beats_ms,
          "coverage" => coverage,
          "quality" => quality,
          "stage_versions" => stage_versions,
          "source" => source,
          "delivery" => delivery,
          "warnings" => warnings
        }
      end
    end
  end
end
