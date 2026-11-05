module WritersRoom
  module Engines
    module Divination
      class CosmologicalClock
        attr_reader :name, :scale, :current_date, :tick_count

        def initialize(name: :cosmological, scale: :macro, start_date: nil)
          @name = name
          @scale = scale.to_sym
          @current_date = if start_date
            start_date.respond_to?(:to_date) ? start_date.to_date : Date.parse(start_date.to_s)
          else
            Date.today
          end
          @tick_count = 0
          @handlers = []
          @running = false
        end

        def on_tick(&block)
          @handlers << block
        end

        def running?
          @running
        end

        def start!
          @running = true
          self
        end

        def stop!
          @running = false
          self
        end

        def tick!
          return unless @running
          @tick_count += 1
          advance_date
          context = build_tick_context
          @handlers.each { |h| h.call(context) }
          publish_tick(context)
          context
        end

        def set_date(date)
          @current_date = date.respond_to?(:to_date) ? date.to_date : Date.parse(date.to_s)
        end

        def current_state
          build_tick_context
        end

        def macro_cycle
          {
            platonic_year: CycleData.platonic_year,
            astrological_age: current_astrological_age,
            galactic_season: CycleData.galactic_season
          }
        end

        def moderate_cycle
          {
            year: @current_date.year,
            tropical_year: CycleData.earth_tropical_year,
            season: current_season,
            timewave_value: TimewaveData.value_for_date(@current_date),
            timewave_novelty: TimewaveData.novelty_for_date(@current_date)
          }
        end

        def micro_cycle
          {
            day_of_year: @current_date.yday,
            day_of_week: @current_date.wday,
            hexagram: HexagramMapping.hexagram_for_date(@current_date),
            timewave_index: TimewaveData.index_by_date(@current_date)
          }
        end

        def historical_resonance
          year = @current_date.year
          events = HistoryData.events_for_year(year)
          return { events: [], hexagram: nil } if events.empty?

          mapped = HexagramMapping.map_events_to_hexagrams(events)
          {
            events: mapped,
            hexagram: mapped.first&.dig(:hexagram_name),
            event_count: mapped.size
          }
        end

        def full_reading
          {
            date: @current_date,
            scale: @scale,
            macro: macro_cycle,
            moderate: moderate_cycle,
            micro: micro_cycle,
            historical_resonance: historical_resonance,
            novelty_hexagram: HexagramMapping.novelty_hexagram_for_date(@current_date)
          }
        end

        private

        def advance_date
          case @scale
          when :macro
            @current_date += 365
          when :moderate
            @current_date += 1
          when :micro
            @current_date += Rational(1, 24)
          else
            @current_date += 1
          end
        end

        def build_tick_context
          {
            clock: @name,
            clock_source: @name,
            scale: @scale,
            at: Time.now,
            date: @current_date,
            tick_count: @tick_count,
            macro: macro_cycle,
            moderate: moderate_cycle,
            micro: micro_cycle
          }
        end

        def publish_tick(context)
          return unless defined?(Subtext::TickBus)
          Subtext::TickBus.publish_tick!(context)
        rescue StandardError
          nil
        end

        def current_astrological_age
          year = @current_date.respond_to?(:year) ? @current_date.year : Date.parse(@current_date.to_s).year
          age_index = ((year + 2000) / 2160) % 12
          CycleData::ASTROLOGICAL_AGES[age_index] || CycleData::ASTROLOGICAL_AGES.first
        end

        def current_season
          month = @current_date.month
          case month
          when 3..5 then :spring
          when 6..8 then :summer
          when 9..11 then :autumn
          else :winter
          end
        end
      end
    end
  end
end
