module WritersRoom
	class Memory
		class PresetMemory < Memory
			# Backstory events that shaped the character
			# Treated as EventMemory but marked as preset
			
			# Auto-create FormationMemory on creation
			after_create :form_character_memory
			
			def accessible_to_character?
				false  # Preset is ground truth, character gets Formation
			end
			
			private
			
			def form_character_memory
				FormationMemory.create_from_preset(self, character_profile)
			end
		end
	end
end
