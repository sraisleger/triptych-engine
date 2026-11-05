module Subtext
	module Clocks
		# Wall-time clock. Fires a tick every +interval+ seconds.
		# This clock is used to sync all other clocks to wall time
		class SystemClock < BaseClock
			DEFAULT_INTERVAL = 1.0 # seconds

			attr_reader :tick_interval

			def initialize(name: :system, interval: DEFAULT_INTERVAL, scale: :realtime)
				super(name: name, scale: scale)
				@tick_interval = interval.to_f
				@thread = nil
				@mutex = Mutex.new
			end

			def running?
				@mutex.synchronize { @running }
			end

			def start!
				@mutex.synchronize { return if @running }

				@mutex.synchronize { @running = true }
				@thread = Thread.new do
					loop do
						@mutex.synchronize { break unless @running }
						sleep(@tick_interval)
						@mutex.synchronize { publish_tick! if @running }
					end
				end
				@thread.name = "subtext-clock-#{@name}"
				self
			end

			def stop!
				@mutex.synchronize { @running = false }
				@thread&.kill
				@thread = nil
				self
			end

			# Manually fire a single tick (useful for tests and manual progression).
			def tick!
				publish_tick!
			end
		end
	end
end
