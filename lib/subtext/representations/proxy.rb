module Subtext
	module Representations
		class Proxy
			attr_reader :representation, :source

			def initialize(representation, source_agent)
				@representation = representation
				@source = source_agent
			end

			# Chain more transformations
			def >>(next_transform)
				@source >> next_transform
			end

			# Layer on context (accumulates on source)
			def <<(context_layer)
				@source << context_layer
				Proxy.new(@representation, @source)
			end

			# Observer interface
			def to(observer)
				@source.to(observer)
			end

			# Access source's context stack
			def context_stack
				@source.context_stack
			end

			# Forward method calls to the representation
			def method_missing(method, *args, &block)
				if @representation.respond_to?(method)
					@representation.send(method, *args, &block)
				else
					super
				end
			end

			def respond_to_missing?(method, include_private = false)
				@representation.respond_to?(method, include_private) || super
			end

			def inspect
				"<Subtext::Representations::Proxy for #{@representation.class.name}>"
			end
		end
	end
end
