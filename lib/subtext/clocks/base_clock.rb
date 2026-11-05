module Subtext
	module Clocks
		# Abstract base clock. All clocks publish to TickBus on their schedule.
		# Subclasses must implement: #start!, #stop!, and override #tick_interval if time-based.
		class BaseClock
			attr_reader :name, :scale, :handlers

			def initialize(name:, scale: :default)
				@name     = name
				@scale    = scale
				@handlers = []
				@running  = false
			end

			# Register a callable that will be invoked on each tick.
			# Prefer subscribing via TickBus for decoupled handling.
			def on_tick(&block)
				@handlers << block
			end

			# Wall-time interval in seconds (nil = not time-based).
			def tick_interval
				nil
			end

			def running? = @running
			def start!   = raise(NotImplementedError, "#{self.class}#start!")
			def stop!    = raise(NotImplementedError, "#{self.class}#stop!")

			protected

			def publish_tick!(extra_context = {})
				context = {
					clock:        @name,
					clock_source: @name,
					scale:        @scale,
					at:           Time.current
				}.merge(extra_context)

				@handlers.each { |h| h.call(context) }
				Subtext::TickBus.publish_tick!(context)
			end
		end
	end
end
