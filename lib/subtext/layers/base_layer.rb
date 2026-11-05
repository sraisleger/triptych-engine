module Subtext
	module Layers
		# Finalized BaseLayer interface for Spec 3.
		# All layers are pure state transformers: call(state) => state.
		# Layers MUST NOT produce side-effects — emit events in engines, not layers.
		class BaseLayer
			attr_reader :priority, :enabled

			def initialize(priority: 0, enabled: true, **_opts)
				@priority = priority
				@enabled  = enabled
			end

			# Transform state hash and return the modified hash.
			# Must be overridden by subclasses.
			def call(state)
				enabled ? transform(state) : state
			end

			def enabled? = @enabled

			# Activate/deactivate this layer without removing it from the stack.
			def enable!  = (@enabled = true)
			def disable! = (@enabled = false)

			# Optional label for debugging.
			def label = self.class.name

			protected

			# Subclasses implement this, not call directly.
			def transform(state)
				state
			end
		end
	end
end
