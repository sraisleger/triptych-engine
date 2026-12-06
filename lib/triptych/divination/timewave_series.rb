# frozen_string_literal: true

module Triptych
  module Divination
    # Dense-enough date/value series for rendering the canonical writers_room
    # timewave. Sampling is calendar-stable: the same center date and span
    # always produce the same chart.
    class TimewaveSeries
      DEFAULT_SPAN_DAYS = 241
      DEFAULT_POINTS = 161

      def self.call(center_date:, span_days: DEFAULT_SPAN_DAYS, points: DEFAULT_POINTS)
        new(center_date: center_date, span_days: span_days, points: points).call
      end

      def initialize(center_date:, span_days:, points:)
        @center_date = center_date.to_date
        @span_days = span_days.to_i.clamp(31, 3650)
        @points = points.to_i.clamp(33, 733)
      end

      def call
        start_date = @center_date - (@span_days / 2)
        step = @span_days.to_f / (@points - 1)
        rows = (0...@points).map do |idx|
          date = start_date + (idx * step).round
          value = WritersRoom::Engines::Divination::TimewaveData.value_for_date(date).to_f
          { date: date, value: value }
        end
        values = rows.map { |row| row[:value] }

        {
          start_date: start_date,
          end_date: start_date + @span_days,
          center_date: @center_date,
          min: values.min || 0.0,
          max: values.max || 0.0,
          points: rows
        }
      end
    end
  end
end
