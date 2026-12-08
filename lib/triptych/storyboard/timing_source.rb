# frozen_string_literal: true

module Triptych
  module Storyboard
    # Profiler-first timing adapter for storyboard scenes. AudioProfiler stores
    # float seconds; this object is the single conversion boundary into the
    # storyboard contract's integer milliseconds.
    class TimingSource
      class << self
        def for_item(item)
          new(profile: item&.live_profile, item:).song_timing
        end

        def for_profile(profile)
          new(profile:).song_timing
        end
      end

      def initialize(profile:, item: nil, song_key: nil)
        @profile = profile
        @item = item
        @song_key = song_key
      end

      def song_timing
        return empty_timing(reason: "no audio profile") unless profile

        sections_data = profile.sections_data.to_h
        acoustic_data = profile.acoustic_data.to_h
        source_meta = profile.source_meta.to_h
        lines = normalize_lines(sections_data["lines"] || [])
        sections = normalize_sections(sections_data["sections"] || [])
        beats = Array(acoustic_data["beat_times"]).filter_map { |v| ms(v) }.sort
        duration = ms(source_meta["duration_sec"]) || infer_duration(sections, lines, beats)
        if sections.empty? && lines.empty? && duration.to_i.positive?
          fallback = structure_fallback(beats)
          if fallback
            sections = fallback["sections"]
            lines = fallback["lines"]
          end
        end
        warnings = []
        warnings << "low lyric-alignment coverage" if coverage(sections_data).present? && coverage(sections_data).to_f < 0.6
        warnings << "sections missing despite aligned lines" if sections.empty? && lines.any?
        warnings << "lyric sync skipped or unavailable" if lines.empty? && sections.empty?

        SongTiming.new(
          duration_ms: duration,
          sections:,
          lines:,
          beats_ms: beats,
          coverage: coverage(sections_data),
          quality: quality_for(sections, lines),

          stage_versions: profile.stage_versions.to_h,
          delivery: sections_data["delivery"].to_h,
          source: {
            "adapter" => "audio_profile",
            "audio_profile_id" => profile.id,
            "file_path" => profile.file_path,
            "title" => profile.title,
            "status" => profile.status,
            "item_id" => item&.id
          },
          warnings:
        )
      end

      private

      attr_reader :profile, :item, :song_key

      def normalize_sections(raw_sections)
        Array(raw_sections).each_with_index.filter_map do |section, idx|
          start_ms = ms(section["start"] || section[:start])
          end_ms = ms(section["end"] || section[:end])
          next unless start_ms && end_ms && end_ms > start_ms

          {
            "ordinal" => idx,
            "label" => section["label"] || section[:label],
            "kind" => section["kind"] || section[:kind],
            "start_ms" => start_ms,
            "end_ms" => end_ms,
            "confidence" => section["confidence"] || section[:confidence],
            "snapped" => section["snapped"] || section[:snapped]
          }
        end.sort_by { |s| s["start_ms"] }
      end

      def normalize_lines(raw_lines)
        Array(raw_lines).each_with_index.filter_map do |line, idx|
          start_ms = ms(line["start"] || line[:start])
          end_ms = ms(line["end"] || line[:end])
          next unless start_ms && end_ms && end_ms >= start_ms

          {
            "ordinal" => idx,
            "index" => line["index"] || line[:index],
            "section" => line["section"] || line[:section],
            "text" => line["text"] || line[:text],
            "start_ms" => start_ms,
            "end_ms" => end_ms,
            "confidence" => line["confidence"] || line[:confidence],
            "heard" => line["heard"] || line[:heard]
          }
        end.sort_by { |l| l["start_ms"] }
      end

      def quality_for(sections, lines)
        return "none" if lines.empty? && sections.empty?
        estimated = lines.any? { |l| l["estimated"] } || sections.any? { |s| s["estimated"] }
        return "estimated" if estimated
        return "measured" if lines.any?

        "estimated"
      end

      def coverage(sections_data)
        value = sections_data["coverage"]
        value.nil? ? nil : value.to_f
      end

      def infer_duration(sections, lines, beats)
        candidates = []
        candidates << sections.map { |s| s["end_ms"] }.max if sections.any?
        candidates << lines.map { |l| l["end_ms"] }.max if lines.any?
        candidates << beats.max if beats.any?
        candidates.compact.max
      end

      def structure_fallback(beats)
        return nil unless song_key

        lyrics = LyricsReference.for(song_key)
        return nil unless lyrics&.lines&.any?

        duration = ms(profile.source_meta.to_h["duration_sec"])
        return nil unless duration.to_i.positive?

        StructureAligner.call(lyrics:, duration_ms: duration, beats_ms: beats)
      end

      def ms(value)
        return nil if value.nil?
        (value.to_f * 1000).round
      end

      def empty_timing(reason:)
        SongTiming.new(
          duration_ms: nil,
          sections: [],
          lines: [],
          beats_ms: [],
          coverage: nil,
          quality: "none",
          stage_versions: {},
          delivery: {},
          source: { "adapter" => "audio_profile", "item_id" => item&.id },
          warnings: [reason]
        )
      end
    end
  end
end
