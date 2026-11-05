module WritersRoom
	module CharacterProfile
		class ReinforcementTracker
			# Manages memory reinforcement and entrainment
			
			REINFORCEMENT_DECAY = 0.005  # Per day
			MAX_REINFORCEMENT = 10.0
			
			attr_reader :profile
			
			def initialize(profile)
				@profile = profile
			end
			
			# Reinforce a memory (called when recalled)
			def reinforce(memory, strength: 1.0)
				# Reinforcement increases when memory is recalled
				# But also decays over time since last reinforcement
				
				time_since_last = Time.current - (memory.last_recalled_at || memory.formed_at)
				days_elapsed = time_since_last / 1.day
				
				# Calculate decay since last reinforcement
				decay = REINFORCEMENT_DECAY * days_elapsed
				current_reinforcement = [memory.reinforcement - decay, 0.0].max
				
				# Add new reinforcement
				new_reinforcement = [current_reinforcement + strength, MAX_REINFORCEMENT].min
				
				memory.update!(
					reinforcement: new_reinforcement,
					last_recalled_at: Time.current,
					recall_count: memory.recall_count + 1
				)
				
				new_reinforcement
			end
			
			# Calculate entrainment (resistance to decay)
			def calculate_entrainment(memory)
				# Entrainment = how resistant to forgetting
				# Function of: initial intensity × reinforcement × recency
				
				initial_strength = memory.emotional_intensity / 10.0
				reinforcement_factor = memory.reinforcement / MAX_REINFORCEMENT
				
				# Recent reinforcement matters more
				recency = if memory.last_recalled_at
					days_ago = (Time.current - memory.last_recalled_at) / 1.day
					Math.exp(-days_ago / 30.0)  # Exponential decay over ~30 days
				else
					0.0
				end
				
				# Weighted combination
				(initial_strength * 0.4) + (reinforcement_factor * 0.4) + (recency * 0.2)
			end
			
			# Check if memory needs reinforcement
			def needs_reinforcement?(memory, threshold: 3.0)
				memory.reinforcement < threshold
			end
			
			# Batch reinforce related memories
			def reinforce_related(primary_memory, related_memories, strength: 0.5)
				# When recalling one memory, related memories get partial reinforcement
				related_memories.each do |related|
					reinforce(related, strength: strength)
				end
			end
		end
	end
end
