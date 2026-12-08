# frozen_string_literal: true

module Triptych
  module Divination
    # Maps CosmologicalClock's macro/moderate/micro reading onto the
    # AudioProfiler catalog. This is deliberately heuristic: P0 data-quality
    # work is still open, so missing semantic data degrades to acoustic fit
    # rather than excluding otherwise playable tracks.
    class CosmologicalTrackset
      DEFAULT_LIMIT = 14
      SEASON_MOODS = {
        spring: %w[hopeful restless uplifting bright],
        summer: %w[radiant energetic joyful driving],
        autumn: %w[brooding nostalgic noir wistful],
        winter: %w[hushed atmospheric mournful ethereal]
      }.freeze
      SEASON_BRIGHTNESS = { spring: 0.62, summer: 0.78, autumn: 0.42, winter: 0.28 }.freeze
      SIGN_ELEMENTS = {
        "Pisces" => "water", "Aries" => "fire", "Taurus" => "earth", "Gemini" => "air",
        "Cancer" => "water", "Leo" => "fire", "Virgo" => "earth", "Libra" => "air",
        "Scorpio" => "water", "Sagittarius" => "fire", "Capricorn" => "earth", "Aquarius" => "air"
      }.freeze
      HEXAGRAM_MOOD_AXES = %w[chill energetic romantic epic aggressive uplifting happy sexy].freeze

      attr_reader :date, :profiles, :limit, :overlay, :timewave_zero_date

      def initialize(date:, profiles:, limit: DEFAULT_LIMIT, overlay: nil, timewave_zero_date: nil)
        @date = date.to_date
        @timewave_zero_date = timewave_zero_date
        @profiles = profiles
        @limit = limit.to_i.clamp(6, 16)
        @overlay = overlay
      end

      def call
        reading = clock.full_reading
        axes = axes_for(reading)
        scored = profiles.filter_map { |profile| score_profile(profile, axes) }
        ranked = scored.sort_by { |row| -row[:score] }
                       .uniq { |row| Triptych::Radio::SongKey.for_profile(row[:profile]) }
        overlay_result = overlay&.apply(ranked, limit: limit, fav_profiles: overlay.fav_profiles_in(profiles))
        selected = overlay_result ? overlay_result[:rows] : ranked.first(limit)

        {
          reading: reading,
          axes: axes,
          pool_size: scored.size,
          selections: sequence(selected, axes[:trend]),
          overlay: overlay_result ? overlay_result[:summary].merge("honored" => true) : { "honored" => false }
        }
      end

      private

      def clock
        @clock ||= WritersRoom::Engines::Divination::CosmologicalClock.new(start_date: date, timewave_zero_date: timewave_zero_date)
      end

      def axes_for(reading)
        novelty = reading.dig(:moderate, :timewave_novelty).to_h
        pressure = ((novelty[:total] || novelty["total"]).to_f / 80.0).clamp(0.05, 1.0)
        season = reading.dig(:moderate, :season).to_s.to_sym
        sign = reading.dig(:macro, :astrological_age, :sign).to_s
        element = SIGN_ELEMENTS[sign] || "water"
        hexagram = reading.dig(:micro, :hexagram).to_h
        hex_seq = (hexagram[:seq] || hexagram["seq"]).to_i
        hex_mood = HEXAGRAM_MOOD_AXES[hex_seq % HEXAGRAM_MOOD_AXES.size]
        trend = novelty_trend

        {
          novelty_total: (novelty[:total] || novelty["total"]).to_i,
          novelty_pressure: pressure.round(3),
          novelty_trend: trend,
          energy_target: (0.18 + (pressure * 0.72)).round(3),
          tempo_target: (72 + (pressure * 64)).round(1),
          brightness_target: (SEASON_BRIGHTNESS.fetch(season, 0.5) + ((pressure - 0.5) * 0.18)).clamp(0.1, 0.9).round(3),
          mode_bias: %w[water earth].include?(element) ? "minor" : "major",
          sign_element: element,
          mood_words: (SEASON_MOODS.fetch(season, []) + [hex_mood]).uniq,
          hexagram_mood: hex_mood,
          phase_arc: arc_for(trend),
          trend: trend
        }
      end

      def novelty_trend
        now = WritersRoom::Engines::Divination::TimewaveData.value_for_date(date, zero_date: timewave_zero_date || WritersRoom::Engines::Divination::TimewaveData::ZERO_POINT).to_f
        before = WritersRoom::Engines::Divination::TimewaveData.value_for_date(date - 3, zero_date: timewave_zero_date || WritersRoom::Engines::Divination::TimewaveData::ZERO_POINT).to_f
        delta = now - before
        return :stable if delta.abs < 0.01

        delta.positive? ? :rising : :falling
      end

      def arc_for(trend)
        case trend
        when :rising then "low opening → gathering novelty → bright release"
        when :falling then "high strange weather → descent → resolution"
        else "low opening → midpoint bloom → quiet return"
        end
      end

      def score_profile(profile, axes)
        acoustic = profile.acoustic_data.to_h
        return nil if acoustic.blank?

        semantic = profile.semantic_data.to_h
        energy = acoustic["energy"].to_f
        bpm = acoustic["bpm"].to_f
        brightness = brightness_for(acoustic)
        mood = mood_score(semantic, axes)
        mode = mode_score(acoustic, axes[:mode_bias])

        energy_score = closeness(energy, axes[:energy_target], 0.55)
        tempo_score = bpm.positive? ? closeness(bpm, axes[:tempo_target], 70.0) : 0.45
        brightness_score = brightness ? closeness(brightness, axes[:brightness_target], 0.65) : 0.45

        score = (
          (energy_score * 0.32) +
          (tempo_score * 0.18) +
          (brightness_score * 0.14) +
          (mood[:score] * 0.27) +
          (mode * 0.09)
        ).round(4)

        {
          profile: profile,
          title: profile.title.to_s.presence || File.basename(profile.file_path.to_s, ".*"),
          score: score,
          energy: energy.round(3),
          bpm: bpm.round(1),
          key: acoustic["key"],
          matched_moods: mood[:matched],
          reason: reason_for(energy_score, tempo_score, mood[:matched], axes)
        }
      end

      def brightness_for(acoustic)
        centroid = acoustic["spectral_centroid_hz"].to_f
        return nil unless centroid.positive?

        ((centroid - 800.0) / 2700.0).clamp(0.0, 1.0)
      end

      def mood_score(semantic, axes)
        mood_text = Array(semantic["moods"]).join(" ").downcase
        matched = axes[:mood_words].select { |word| mood_text.include?(word.to_s.downcase) }
        return { score: 0.38, matched: [] } if mood_text.blank?

        score = matched.any? ? (0.55 + (matched.size * 0.14)).clamp(0.0, 1.0) : 0.18
        { score: score, matched: matched }
      end

      def mode_score(acoustic, bias)
        key = acoustic["key"].to_s.downcase
        return 0.5 unless key.include?("major") || key.include?("minor")

        key.include?(bias) ? 1.0 : 0.25
      end

      def closeness(value, target, tolerance)
        (1.0 - ((value.to_f - target.to_f).abs / tolerance)).clamp(0.0, 1.0)
      end

      def sequence(rows, trend)
        rows = rows.sort_by { |row| row[:energy].to_f }
        case trend
        when :rising
          rows
        when :falling
          rows.reverse
        else
          return rows if rows.size < 5

          quiet_close = rows.shift
          rows + [quiet_close]
        end
      end

      def reason_for(energy_score, tempo_score, matched, axes)
        parts = []
        parts << "energy fit" if energy_score >= 0.72
        parts << "tempo fit" if tempo_score >= 0.72
        parts << "mood: #{matched.join('/')}" if matched.any?
        parts << "novelty #{axes[:novelty_trend]}"
        parts.join(" · ")
      end
    end
  end
end
