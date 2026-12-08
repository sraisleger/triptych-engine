# frozen_string_literal: true

module Triptych
  module Divination
    # Resolves AxisMapper pool queries against the multiplex-era catalog:
    # AudioProfiler profiles of full tracks. TracksetResolver remains in place
    # for the older sqlite/stem world; this sibling is what divination players
    # inject into Dealer when they need a playable lane.
    class AudioProfileResolver
      DEFAULT_LIMIT = 14
      STOP_WORDS = %w[the a an of and or in on at to for with from by].freeze

      attr_reader :profiles, :limit

      def initialize(profiles: nil, limit: DEFAULT_LIMIT)
        @profiles = profiles || AudioProfiler::AudioProfile.where.not(acoustic_data: nil).order(:title).to_a
        @limit = limit.to_i.clamp(1, 64)
      end

      def resolve(pool_query)
        query = normalize_hash(pool_query || {})
        candidates = profiles.filter_map { |profile| candidate_for(profile, query, strict: true) }
        relaxed = candidates.empty?
        candidates = profiles.filter_map { |profile| candidate_for(profile, query, strict: false) } if relaxed
        candidates.sort_by { |row| [-row[:score], row[:title].to_s.downcase, row[:profile].id] }
                  .uniq { |row| Triptych::Radio::SongKey.for_profile(row[:profile]) }
                  .first(limit)
                  .map { |row| format_track(row.merge(relaxed: relaxed)) }
      end

      def resolve_for_phase(pool_query, phase)
        phase_query = AxisMapper.new.phase_query(normalize_hash(pool_query || {}), phase.to_sym)
        resolve(phase_query)
      end

      def count(pool_query)
        resolve(pool_query).size
      end

      private

      def candidate_for(profile, query, strict:)
        acoustic = profile.acoustic_data.to_h
        return nil if acoustic.blank?

        semantic = profile.semantic_data.to_h
        energy = acoustic["energy"].to_f
        bpm = acoustic["bpm"].to_f
        time_signature = acoustic["time_signature"].presence || "4/4"
        vocal = vocal_present?(semantic)

        if strict
          return nil unless within_bounds?(energy, constraint(query, :energy))
          return nil unless within_bounds?(bpm, constraint(query, :tempo))
          return nil if tempo_outside_tightness?(bpm, query)
          return nil if query[:time_signature].present? && time_signature != query[:time_signature].to_s
          return nil if Array(query[:exclude_time_signatures]).map(&:to_s).include?(time_signature)
          return nil if truthy?(query[:require_vocal]) && !vocal
          return nil if truthy?(query[:prefer_instrumental]) && vocal
        end

        terms = query_terms(query)
        matched = matched_terms(profile, terms)
        score = score_for(energy, bpm, query, terms, matched)
        title = profile.title.to_s.presence || File.basename(profile.file_path.to_s, ".*")

        {
          profile: profile,
          title: title,
          score: score,
          energy: energy,
          bpm: bpm,
          time_signature: time_signature,
          duration: acoustic["duration_sec"] || profile.source_meta.to_h["duration_sec"],
          key: acoustic["key"],
          vocal: vocal,
          matched_terms: matched,
          reason: reason_for(query, matched, energy, bpm)
        }
      end

      def format_track(row)
        {
          id: row[:profile].id,
          suno_id: row[:profile].source_meta.to_h.dig("tags", "suno_id"),
          type: "audio_profile",
          title: row[:title],
          artist: row[:profile].semantic_data.to_h.dig("artist") || row[:profile].context_meta.to_h["artist"],
          bpm: row[:bpm].positive? ? row[:bpm].round(1) : nil,
          energy: row[:energy].round(3),
          key: row[:key],
          time_signature: row[:time_signature],
          duration: row[:duration],
          file_path: row[:profile].file_path,
          transient_map_path: nil,
          has_vocal_stems: row[:vocal],
          dedup_status: nil,
          lineage: {},
          profile: row[:profile],
          score: row[:score],
          matched_terms: row[:matched_terms],
          reason: [row[:reason], (row[:relaxed] ? "relaxed constraints" : nil)].compact.join(" · "),
          relaxed_fit: row[:relaxed]
        }
      end

      def normalize_hash(value)
        value.to_h.each_with_object({}) do |(key, item), memo|
          memo[key.to_sym] = item.is_a?(Hash) ? normalize_hash(item) : item
        end
      end

      def constraint(query, key)
        normalize_hash(query[key] || {})
      end

      def within_bounds?(value, bounds)
        min = bounds[:min]
        max = bounds[:max]
        return false if min.present? && value < min.to_f
        return false if max.present? && value > max.to_f

        true
      end

      def tempo_outside_tightness?(bpm, query)
        tempo = constraint(query, :tempo)
        tightness = tempo[:tightness].to_f
        anchor = query[:anchor_bpm].to_f
        return false unless tightness.positive? && anchor.positive? && bpm.positive?

        bpm < (anchor * (1.0 - tightness)) || bpm > (anchor * (1.0 + tightness))
      end

      def vocal_present?(semantic)
        vocal = normalize_hash(semantic["vocal_profile"] || {})
        return vocal[:present] unless vocal[:present].nil?

        %w[male female androgynous mixed].include?(vocal[:gender].to_s)
      end

      def query_terms(query)
        raw_terms = Array(query[:works]) + Array(query[:style_cohorts]) +
                    Array(query[:section_kinds]) + Array(query[:mood_words]) +
                    Array(query[:arrangement_bias])

        raw_terms.flat_map do |term|
          card = WritersRoom::Engines::Divination::TarotData.find_by_name(term)
          card ? [card[:name], *Array(card[:keywords])] : term
        end.flat_map { |term| term.to_s.downcase.split(/[^a-z0-9]+/) }
           .reject { |term| term.blank? || STOP_WORDS.include?(term) }
           .uniq
      end

      def matched_terms(profile, terms)
        haystack = [
          profile.title,
          Array(profile.semantic_data.to_h["primary_genres"]).join(" "),
          Array(profile.semantic_data.to_h["subgenres"]).join(" "),
          Array(profile.semantic_data.to_h["moods"]).join(" "),
          profile.semantic_data.to_h["summary"],
          profile.semantic_data.to_h["themes"],
          profile.context_meta.to_h.values.join(" "),
          profile.source_meta.to_h["tags"].to_h.values.join(" ")
        ].join(" ").downcase

        terms.select { |term| haystack.include?(term) }
      end

      def score_for(energy, bpm, query, terms, matched)
        energy_fit = range_fit(energy, constraint(query, :energy), fallback: 0.58)
        tempo_fit = range_fit(bpm, constraint(query, :tempo), fallback: bpm.positive? ? 0.58 : 0.35)
        semantic_fit = terms.empty? ? 0.50 : (0.30 + ((matched.size.to_f / terms.size) * 0.70)).clamp(0.0, 1.0)
        vocal_fit = truthy?(query[:require_vocal]) || truthy?(query[:prefer_instrumental]) ? 1.0 : 0.55

        ((energy_fit * 0.28) + (tempo_fit * 0.18) + (semantic_fit * 0.42) + (vocal_fit * 0.12)).round(4)
      end

      def range_fit(value, bounds, fallback: 0.5)
        min = bounds[:min]
        max = bounds[:max]
        return fallback unless min.present? || max.present?

        lower = (min.presence || 0.0).to_f
        upper = (max.presence || 1.0).to_f
        target = (lower + upper) / 2.0
        tolerance = [(upper - lower) / 2.0, 0.001].max
        (1.0 - ((value.to_f - target).abs / (tolerance * 1.8))).clamp(0.0, 1.0)
      end

      def reason_for(query, matched, energy, bpm)
        parts = []
        energy_q = constraint(query, :energy)
        tempo_q = constraint(query, :tempo)
        parts << "energy #{energy.round(2)}" if energy_q.any?
        parts << "tempo #{bpm.round(1)}" if tempo_q.any?
        parts << "terms: #{matched.first(5).join('/')}" if matched.any?
        parts << "acoustic profile" if parts.empty?
        parts.join(" · ")
      end

      def truthy?(value)
        value == true || %w[true 1].include?(value.to_s)
      end
    end
  end
end
