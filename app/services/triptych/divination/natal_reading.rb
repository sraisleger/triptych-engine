# frozen_string_literal: true

module Triptych
  module Divination
    # Lightweight symbolic natal reading: no houses, locations, or ephemeris.
    # The birth date establishes a personal timewave zero and simple solar,
    # seasonal, elemental, and hexagram correspondences.
    class NatalReading
      SIGNS = [
        ["Capricorn", 1, 1, 1, 19, "earth", "cardinal"], ["Aquarius", 1, 20, 2, 18, "air", "fixed"],
        ["Pisces", 2, 19, 3, 20, "water", "mutable"], ["Aries", 3, 21, 4, 19, "fire", "cardinal"],
        ["Taurus", 4, 20, 5, 20, "earth", "fixed"], ["Gemini", 5, 21, 6, 20, "air", "mutable"],
        ["Cancer", 6, 21, 7, 22, "water", "cardinal"], ["Leo", 7, 23, 8, 22, "fire", "fixed"],
        ["Virgo", 8, 23, 9, 22, "earth", "mutable"], ["Libra", 9, 23, 10, 22, "air", "cardinal"],
        ["Scorpio", 10, 23, 11, 21, "water", "fixed"], ["Sagittarius", 11, 22, 12, 21, "fire", "mutable"],
        ["Capricorn", 12, 22, 12, 31, "earth", "cardinal"]
      ].freeze

      def self.call(birth_date:, date: Date.current)
        new(birth_date: birth_date, date: date).call
      end

      def initialize(birth_date:, date:)
        @birth_date = birth_date.to_date
        @date = date.to_date
      end

      def call
        clock = WritersRoom::Engines::Divination::CosmologicalClock.new(
          start_date: @date,
          timewave_zero_date: @birth_date
        )
        reading = clock.full_reading
        sign = sun_sign(@birth_date)
        reading.merge(
          natal: {
            birth_date: @birth_date,
            sun_sign: sign[:sign],
            element: sign[:element],
            modality: sign[:modality],
            season: season_for(@birth_date),
            day_hexagram: WritersRoom::Engines::Divination::HexagramMapping.hexagram_for_date(@birth_date),
            personal_wave_day: (@date - @birth_date).to_i.abs,
            personal_wave_phase: WritersRoom::Engines::Divination::TimewaveData.index_by_date(@date, zero_date: @birth_date),
            chinese_zodiac: %w[Rat Ox Tiger Rabbit Dragon Snake Horse Goat Monkey Rooster Dog Pig][(@birth_date.year - 4) % 12]
          }
        )
      end

      private

      def sun_sign(date)
        md = (date.month * 100) + date.day
        row = SIGNS.find do |_sign, sm, sd, em, ed, _element, _modality|
          md >= (sm * 100 + sd) && md <= (em * 100 + ed)
        end
        { sign: row[0], element: row[5], modality: row[6] }
      end

      def season_for(date)
        case date.month
        when 3..5 then :spring
        when 6..8 then :summer
        when 9..11 then :autumn
        else :winter
        end
      end
    end
  end
end
