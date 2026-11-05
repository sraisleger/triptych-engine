module Subtext
	# Representable mixin — gives any object the Rep DSL:
	#   agent >> :narrative          # "become" narrative representation
	#   agent << :suspicious         # "absorb" context layer
	#   agent.to(observer)           # "as seen by" observer
	#   agent.narrative.speak("hi")  # shorthand accessor
	#
	# Include this module and call `represents_as` at the class level to register concrete representations.
	
	module Representable
		def self.included(base)
			base.extend(ClassMethods)
		end

		module ClassMethods
			def represents_as(type, representation_class)
				representation_registry[type] = representation_class
			end

			def representation_registry
				@representation_registry ||= {}
			end
		end

		def representations
			@representations ||= Representations::Engine.new(self)
		end

		def as(type, context = {})
			full_context = context.dup
			full_context[:stack] = @rep_context_stack if @rep_context_stack && !@rep_context_stack.empty?
			representations.as(type, full_context)
		end

		# >> is "transform into" or "becoming"
		def >>(representation_type)
			if representation_type.is_a?(Array)
				return Representations::GroupContext.new([self] + representation_type)
			elsif representation_type.respond_to?(:call)
				return representation_type.call(self)
			else
				transformed = representations.as(representation_type)
				return Representations::Proxy.new(transformed, self)
			end
		end

		# << is "absorb context" or "layer on" (MUTABLE)
		def <<(context_modifier)
			@rep_context_stack ||= Representations::ContextStack.new
			@rep_context_stack.push(context_modifier)
			self
		end

		# Apply a context modifier
		def apply_rep_context_modifier(modifier)
			@rep_context_stack ||= Representations::ContextStack.new
			@rep_context_stack.push(modifier: modifier)
			self
		end

		# .to() is "as seen by" or "interface for"
		def to(observer)
			observer_repr = representations.as_observed_by(observer)
			Representations::ObserverProxy.new(observer_repr, observer)
		end

		def rep_context_stack
			@rep_context_stack ||= Representations::ContextStack.new
		end

		def clear_rep_context
			@rep_context_stack = Representations::ContextStack.new
			self
		end

		def invalidate_representations
			representations.invalidate_cache
			self
		end
	end
end
