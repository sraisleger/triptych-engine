module WritersRoom
	class Memory
		class FormationMemory < Memory
			# Character's ORIGINAL experience of an event
			# This is the 1st encoding - subjective, filtered through profile
			
			belongs_to :source_event, class_name: 'EventMemory', foreign_key: :source_id, optional: true
			has_many :recalls, class_name: 'RecallMemory', foreign_key: :parent_memory_id, dependent: :destroy
			
			# Callbacks
			before_create :calculate_initial_clarity
			before_create :capture_emotional_state
			
			# === FACTORY METHODS ===
			
			def self.create_from_event(event_memory, character_profile)
				# Process event through profile's psychological filters
				filtered_content = character_profile.interpret_event(event_memory.content)
				
				create!(
					character_profile: character_profile,
					source: event_memory.source,
					parent_memory: event_memory,
					content: filtered_content,
					original_content: event_memory.content,  # Store ground truth for entropy calc
					emotional_intensity: event_memory.emotional_intensity || 0.0,
					recall_triggers: event_memory.recall_triggers,
					memorable: event_memory.memorable
				)
			end
			
			def self.create_from_preset(preset_memory, character_profile)
				# Similar to event, but from backstory
				filtered_content = character_profile.interpret_event(preset_memory.content)
				
				create!(
					character_profile: character_profile,
					source: preset_memory.source,
					parent_memory: preset_memory,
					content: filtered_content,
					original_content: preset_memory.content,
					emotional_intensity: preset_memory.emotional_intensity || 0.0,
					recall_triggers: preset_memory.recall_triggers,
					memorable: preset_memory.memorable,
					formed_at: preset_memory.formed_at || Time.current
				)
			end
			
			# === INSTANCE METHODS ===
			
			# Accuracy of formation vs ground truth
			def accuracy
				return 1.0 unless original_content.present?
				
				# Simple similarity metric (could use Levenshtein distance)
				original_words = original_content.split.map(&:downcase)
				formed_words = content.split.map(&:downcase)
				
				common_words = original_words & formed_words
				total_words = original_words.length
				
				return 1.0 if total_words.zero?
				common_words.length.to_f / total_words
			end
			
			# Create a RecallMemory from this formation
			def create_recall
				RecallMemory.create_from_formation(self, character_profile)
			end
			
			private
			
			def calculate_initial_clarity
				# State-dependent encoding
				# High anxiety/exhaustion reduces clarity at formation
				return unless emotional_state_at_formation.present?
				
				anxiety = emotional_state_at_formation['anxiety'] || 5.0
				exhaustion = emotional_state_at_formation['exhaustion'] || 5.0
				
				# Base clarity reduced by stress
				stress_penalty = (anxiety + exhaustion) / 40.0  # Max 0.5 penalty
				self.clarity = 1.0 - stress_penalty
				self.clarity = [[self.clarity, 0.3].max, 1.0].min  # Clamp 0.3-1.0
			end
			
			def capture_emotional_state
				self.emotional_state_at_formation ||= character_profile.psychological_state.dup
			end
		end
	end
end
