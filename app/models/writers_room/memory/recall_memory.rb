module WritersRoom
	class Memory
		class RecallMemory < Memory
			# Character's REINTERPRETED memory
			# Created when FormationMemory is recalled
			# Content is filtered through CURRENT psychological state
			
			belongs_to :formation, class_name: 'FormationMemory', foreign_key: :parent_memory_id
			
			# === FACTORY METHOD ===
			
			def self.create_from_formation(formation_memory, character_profile)
				# Calculate current clarity with entropy
				calculator = EntropyCalculator.new(character_profile)
				current_clarity = calculator.calculate_current_clarity(formation_memory)
				
				# Reinterpret through current psychological state
				reinterpreted = character_profile.reinterpret_memory(
					formation_memory.content,
					current_clarity,
					formation_memory.formed_at
				)
				
				create!(
					character_profile: character_profile,
					parent_memory: formation_memory,
					source: formation_memory.source,
					content: reinterpreted[:content],
					clarity: reinterpreted[:clarity],
					reinforcement: formation_memory.reinforcement,
					emotional_intensity: formation_memory.emotional_intensity,
					recall_triggers: formation_memory.recall_triggers,
					memorable: formation_memory.memorable
				)
			end
			
			# === INSTANCE METHODS ===
			
			# How much has this recall diverged from original formation?
			def divergence_from_formation
				return 0.0 unless formation.present?
				
				original_words = formation.content.split.map(&:downcase)
				recalled_words = content.split.map(&:downcase)
				
				common_words = original_words & recalled_words
				total_words = [original_words.length, recalled_words.length].max
				
				return 0.0 if total_words.zero?
				1.0 - (common_words.length.to_f / total_words)
			end
			
			# Reflect on this memory (conscious processing)
			def reflect!
				reflected_content = character_profile.reflect_on(content, emotional_intensity)
				
				update!(
					content: reflected_content,
					last_recalled_at: Time.current,
					recall_count: recall_count + 1
				)
				
				# Reflection reinforces the formation
				tracker = ReinforcementTracker.new(character_profile)
				tracker.reinforce(formation) if formation.present?
				
				self
			end
		end
	end
end
