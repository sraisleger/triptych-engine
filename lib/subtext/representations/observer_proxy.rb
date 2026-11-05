module Subtext
	module Representations
		class ObserverProxy
			attr_reader :representation, :observer

			def initialize(representation, observer)
				@representation = representation
				@observer = observer
			end

			# watson.to(:sidekick) creates a "sidekick interface"
			def to(role)
				@representation.as_role_for_observer(role, @observer)
			end

			def visible_attributes
				@representation.visible_attributes
			end

			def available_interactions
				@representation.available_interactions
			end

			# Forward method calls with permission checking
			def method_missing(method, *args, &block)
				if @representation.respond_to?(method)
					if can_access?(method)
						@representation.send(method, *args, &block)
					else
						raise NoMethodError, "Observer #{@observer} cannot access #{method}"
					end
				else
					super
				end
			end

			def respond_to_missing?(method, include_private = false)
				@representation.respond_to?(method, include_private) && can_access?(method) || super
			end

			def inspect
				"<Subtext::Representations::ObserverProxy observer=#{@observer.inspect}>"
			end

			private

			def can_access?(_method)
				true # Subclasses can override for permission checking
			end
		end
	end
end
