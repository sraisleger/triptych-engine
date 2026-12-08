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
