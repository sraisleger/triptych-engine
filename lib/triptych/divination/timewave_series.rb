# frozen_string_literal: true

module Triptych
  module Divination
    # Dense-enough date/value series for rendering the canonical writers_room
    # timewave. Sampling is calendar-stable: the same center date and span
    # always produce the same chart.
    class TimewaveSeries
      DEFAULT_SPAN_DAYS = 241
      DEFAULT_POINTS = 161

      def self.call(center_date:, span_days: DEFAULT_SPAN_DAYS, points: DEFAULT_POINTS, zero_date: nil)
        new(center_date: center_date, span_days: span_days, points: points, zero_date: zero_date).call
      end

      def initialize(center_date:, span_days:, points:, zero_date: nil)
        @center_date = center_date.to_date
        @zero_date = zero_date
        @span_days = span_days.to_i.clamp(31, 3650)
        @points = points.to_i.clamp(33, 733)
      end

      def call
        start_date = @center_date - (@span_days / 2)
        step = @span_days.to_f / (@points - 1)
        rows = (0...@points).map do |idx|
          date = start_date + (idx * step).round
          value = WritersRoom::Engines::Divination::TimewaveData.value_for_date(date, zero_date: @zero_date || WritersRoom::Engines::Divination::TimewaveData::ZERO_POINT).to_f
          components = WritersRoom::Engines::Divination::TimewaveData.components_for_date(date, zero_date: @zero_date || WritersRoom::Engines::Divination::TimewaveData::ZERO_POINT) || {}
          {
            date: date,
            value: value,
            line: components[:line].to_f,
            trigram: components[:trigram].to_f,
            hexagram: components[:hexagram].to_f,
            total: components[:total].to_f
          }
        end
        values = rows.map { |row| row[:value] }
        series_ranges = %i[value line trigram hexagram].each_with_object({}) do |key, ranges|
          series_values = rows.map { |row| row[key] }
          ranges[key] = { min: series_values.min || 0.0, max: series_values.max || 0.0 }
        end

        {
          start_date: start_date,
          end_date: start_date + @span_days,
          center_date: @center_date,
          min: values.min || 0.0,
          max: values.max || 0.0,
          series_ranges: series_ranges,
          points: rows
        }
      end
    end
  end
end
