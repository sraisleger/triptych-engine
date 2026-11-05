module Subtext
	module Mixins
		module InteractionAware
			def self.included(base)
				base.extend(ClassMethods)
			end
			
			module ClassMethods
				def interaction_modifiers
					@interaction_modifiers ||= {}
				end
				
				def modifies_in_interaction(interaction_type, &block)
					interaction_modifiers[interaction_type] = block
				end
			end
			
			def behavioral_modifiers_for_interaction(interaction_type)
				modifier_block = self.class.interaction_modifiers[interaction_type]
				return {} unless modifier_block
				
				# Execute modifier block in context of this dimension
				instance_eval(&modifier_block)
			end
		end
	end
end
