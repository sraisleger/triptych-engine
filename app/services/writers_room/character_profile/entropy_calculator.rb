module WritersRoom
	module CharacterProfile
		class EntropyCalculator
			# Calculates memory clarity degradation over time
			
			attr_reader :profile
			
			def initialize(profile)
				@profile = profile
			end
			
			# Calculate current clarity for a memory
			def calculate_current_clarity(memory)
				# Clarity degrades based on:
				# 1. Time elapsed since formation
				# 2. Base decay rate (character-specific)
				# 3. Reinforcement strength (slows decay)
				# 4. Emotional intensity (trauma resists decay)
				# 5. Current psychological state (stress impairs retrieval)
				
				time_elapsed = Time.current - memory.formed_at
				days_elapsed = time_elapsed / 1.day
				
				# Base entropy loss
				entropy_loss = memory.base_decay_rate * days_elapsed
				
				# Reinforcement reduces entropy
				reinforcement_factor = memory.reinforcement / 10.0  # Normalize to 0-1
				entropy_loss *= (1.0 - reinforcement_factor)
				
				# Emotional intensity creates entrainment
				entropy_loss *= emotional_intensity_modifier(memory.emotional_intensity)
				
				# Calculate degraded clarity
				current_clarity = memory.clarity - entropy_loss
				
				# Apply state-dependent retrieval
				current_clarity *= state_dependent_retrieval_modifier
				
				# Clamp to valid range
				[[current_clarity, 0.1].max, 1.0].min
			end
			
			# How emotional intensity affects decay
			def emotional_intensity_modifier(intensity)
				case intensity
				when 8.0..10.0
					0.3  # Traumatic memories resist decay (70% reduction)
				when 6.0...8.0
					0.6  # Strong emotions slow decay (40% reduction)
				when 4.0...6.0
					1.0  # Normal decay
				when 2.0...4.0
					1.3  # Weak emotions fade faster (30% increase)
				else
					1.5  # Mundane memories fade fastest (50% increase)
				end
			end
			
			# Current psychological state affects retrieval
			def state_dependent_retrieval_modifier
				# Anxiety and exhaustion impair recall
				anxiety = profile.state_value('anxiety')
				exhaustion = profile.state_value('exhaustion')
				
				# High stress reduces clarity
				stress_penalty = (anxiety + exhaustion) / 40.0  # Max 0.5 penalty
				1.0 - stress_penalty
			end
			
			# Predict clarity at future time
			def predict_clarity_at(memory, future_time)
				days_from_now = (future_time - Time.current) / 1.day
				
				# Simple linear projection
				decay_per_day = memory.base_decay_rate * emotional_intensity_modifier(memory.emotional_intensity)
				reinforcement_factor = memory.reinforcement / 10.0
				decay_per_day *= (1.0 - reinforcement_factor)
				
				predicted = memory.clarity - (decay_per_day * days_from_now)
				[[predicted, 0.1].max, 1.0].min
			end
		end
	end
end
