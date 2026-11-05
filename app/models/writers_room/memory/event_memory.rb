module WritersRoom
	class Memory
		class EventMemory < Memory
			# Ground truth - what actually happened (writer's omniscient view)
			# Characters never access this directly
			
			validates :source, presence: true  # Usually Scene or custom Event
			
			def accessible_to_character?
				false  # Only writers/system know ground truth
			end
			
			# Create FormationMemory for a character
			def create_formation_for(character_profile)
				FormationMemory.create_from_event(self, character_profile)
			end
			
			# Event memories don't decay (they're the source of truth)
			def current_clarity
				1.0
			end
		end
	end
end
