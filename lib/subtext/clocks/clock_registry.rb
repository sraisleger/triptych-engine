module Subtext
	module Clocks
		class ClockRegistry < Reg::Registry
			# Reg-backed thread-safe registry of named clocks.
			# Workspaces resolve their clock by name: ClockRegistry.resolve(:system).
			
			class << self
				def instance
					@instance ||= new
				end

				# Delegate class-level calls to the singleton instance.
				def register(name, clock)     = instance.register(name, clock)
				def resolve(name)             = instance.resolve(name)
				def registered?(name)         = instance.registered?(name)
				def all_clocks                = instance.all_clocks
				def start_all!                = instance.start_all!
				def stop_all!                 = instance.stop_all!
				def ensure_defaults!          = instance.ensure_defaults!
				def unregister(name)          = instance.unregister(name)
			end

			def all_clocks
				values
			end

			def start_all!
				all_clocks.each(&:start!)
			end

			def stop_all!
				all_clocks.each(&:stop!)
			end

			# Register the default SystemClock if nothing is registered yet.
			def ensure_defaults!
				return if registered?(:system)

				register(:system, SystemClock.new(name: :system, interval: 1.0))
			end

			def unregister(name)
				delete(name.to_sym)
			end
		end
	end
end
