module Subtext
	module Clocks
		# CompositeClock merges multiple sub-clock tick streams into a single
		# "subtext.tick" topic. Each tick payload carries clock_source so
		# subscribers can filter by scale (e.g. layers only recompute on :realtime).
		class CompositeClock < BaseClock
			def initialize(name: :composite, scale: :composite)
				super
				@sub_clocks = []
			end

			def add_clock(clock)
				@sub_clocks << clock
				clock.on_tick { |ctx| notify_handlers(ctx) }
				self
			end

			def start!
				return if running?

				@running = true
				@sub_clocks.each(&:start!)
				self
			end

			def stop!
				@running = false
				@sub_clocks.each(&:stop!)
				self
			end

			def clocks = @sub_clocks.dup

			private

			def notify_handlers(context)
				enriched = context.merge(source_clock: context[:clock])
				@handlers.each { |h| h.call(enriched) }
			end
		end
	end
end
