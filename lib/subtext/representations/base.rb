module Subtext
	module Representations
		class Base
			attr_reader :source, :context
			attr_accessor :context_layers

			def initialize(source, context = {})
				@source = source
				@context = context
				@context_layers = {}
				@modifiers_applied = []

				after_initialize if respond_to?(:after_initialize, true)
			end

			# Apply context layers from stack
			def apply_context_layers(layers)
				@context_layers.merge!(layers)
				self
			end

			# Apply a context modifier
			def apply_context_modifier(modifier)
				@modifiers_applied << modifier

				case modifier.type
				when :deadline_pressure then apply_deadline_pressure(modifier)
				when :emotional_state   then apply_emotional_state(modifier)
				when :focus             then apply_focus_mode(modifier)
				when :collaboration     then apply_collaboration_style(modifier)
				else apply_custom_modifier(modifier)
				end

				self
			end

			# Chain to another representation
			def as(representation_type, context = {})
				@source.as(representation_type, context.merge(@context))
			end

			# Get context value
			def context_value(key, default = nil)
				@context_layers[key] || @context[key] || default
			end

			# Check if context layer is active
			def has_context?(key)
				@context_layers.key?(key) || @context.key?(key)
			end

			# Get all active modifiers
			def active_modifiers
				@modifiers_applied
			end

			def inspect
				"<#{self.class.name} source=#{@source.class.name} context=#{@context.inspect}>"
			end

			protected

			def apply_deadline_pressure(modifier); end
			def apply_emotional_state(modifier); end
			def apply_focus_mode(modifier); end
			def apply_collaboration_style(modifier); end
			def apply_custom_modifier(modifier); end
		end
	end
end
