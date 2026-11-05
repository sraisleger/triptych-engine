module Subtext
	module Dimensions
		class CalculatableDimension < Subtext::BaseDimension
			def initialize(profile, config = {})
				super
				@algorithm        = config[:algorithm]
				@update_frequency = config[:frequency] || :on_state_change
				@dependencies     = config[:depends_on] || []
				@cached_value     = nil
			end

			def subscribe_to_tick
				@tick_counter = 0

				subscription_block = ->(msg) {
					@tick_counter += 1
					
					# Only recompute if frequency matches
					should_recalculate = case @update_frequency
					when :always                 then true
					when :on_state_change        then true # recompute to check if state REALLY changed
					when Integer                 then @tick_counter % @update_frequency == 0
					when ->(f) { f.is_a?(Symbol) } then msg.data[:scale]&.to_sym == @update_frequency
					else false
					end

					recalculate!(clock_source: msg.data[:clock_source]) if should_recalculate
				}

				if @update_frequency.is_a?(Symbol) && @update_frequency != :always && @update_frequency != :on_state_change
					Subtext::TickBus.subscribe_scale(@update_frequency, &subscription_block)
				else
					Subtext::TickBus.subscribe(&subscription_block)
				end
			end

			def current_state
				return @cached_value if cache_valid?

				previous = @cached_value
				@cached_value = @algorithm.respond_to?(:calculate) ? @algorithm.calculate(profile.state, 
                                                                              environmental_context) : @algorithm.call(profile.state)
				@last_calculated = Time.current

				if previous != @cached_value
					emit_state_change!(previous: previous, current: @cached_value)
					profile.invalidate_cache!(self.class.name.split("::").last.underscore)
				end

				@cached_value
			end

			def recalculate!(clock_source: nil)
				@cached_value = nil
				current_state
			end

			private

			def cache_valid?
				return false if @cached_value.nil?
				return false if @update_frequency == :always
				# Additional TTL check logic could go here
				true
			end

			def environmental_context
				profile.object.respond_to?(:effective_state) ? profile.object.effective_state : {}
			end
		end
	end
end
