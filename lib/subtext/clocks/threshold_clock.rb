module Subtext
	module Clocks
		# Dimension-threshold clock — fires when a watched dimension's value crosses a configured boundary. Implemented in Spec 3.

		class ThresholdClock < BaseClock
			def initialize(dimension:, threshold:, name: :threshold, scale: :reactive, direction: :above)
				super(name: name, scale: scale)
				@dimension  = dimension
				@threshold  = threshold
				@direction  = direction # :above or :below
				@last_value = nil
				@subscription = nil
			end

			def start!
				return if running?

				@running      = true
				@subscription = LocalBus.subscribe("subtext.events.dimension_state_changed") do |msg|
					next unless msg.data[:dimension] == @dimension
					check_threshold(msg.data[:new_value], msg.data)
				end
				self
			end

			def stop!
				@running      = false
				@subscription = nil
				self
			end

			private

			def check_threshold(value, event_data)
				crossed = case @direction
				when :above then value >= @threshold && (@last_value.nil? || @last_value < @threshold)
				when :below then value <= @threshold && (@last_value.nil? || @last_value > @threshold)
				end

				publish_tick!(dimension: @dimension, value: value, threshold: @threshold) if crossed
				@last_value = value
			end
		end
	end
end
