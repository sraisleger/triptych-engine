module WritersRoom
	module CharacterProfile
		class MemoryEngine
			# Core service for memory formation, recall, and recollection
			
			attr_reader :profile
			
			def initialize(profile)
				@profile = profile
				@working_memory = WorkingMemoryManager.new(profile)
				@entropy_calc = EntropyCalculator.new(profile)
				@reinforcement = ReinforcementTracker.new(profile)
			end
			
			# === FORMATION ===
			
			# Create FormationMemory from EventMemory
			def form_memory_from_event(event_memory, emotional_impact: {})
				formation = FormationMemory.create_from_event(event_memory, profile)
				
				# Store in working memory (starts in attention tier)
				@working_memory.store(formation, tier: :attention)
				
				# High emotional intensity → immediate focus
				if formation.emotional_intensity > 7.0
					@working_memory.promote(formation.id, from_tier: :attention, to_tier: :focus)
				end
				
				formation
			end
			
			# Create FormationMemory from PresetMemory
			def form_memory_from_preset(preset_memory)
				formation = FormationMemory.create_from_preset(preset_memory, profile)
				
				# Preset memories start in passive tier (background knowledge)
				@working_memory.store(formation, tier: :passive)
				
				formation
			end
			
			# === RECALL ===
			
			# Recall memories matching triggers/emotion
			def recall(triggers: [], emotion: nil, limit: 5)
				# 1. Check working memory first (fastest)
				working_results = search_working_memory(triggers, emotion)
				return working_results.take(limit) if working_results.any?
				
				# 2. Search RecallMemory (character's past recollections)
				recall_results = search_recall_memories(triggers, emotion, limit)
				return recall_results if recall_results.any?
				
				# 3. Search FormationMemory (original experiences)
				formation_results = search_formation_memories(triggers, emotion, limit)
				
				# Create RecallMemory for each Formation accessed
				formation_results.map do |formation|
					recollect(formation)
				end
			end
			
			# === RECOLLECTION ===
			
			# Process FormationMemory through current psychological state
			def recollect(formation_memory, intentional: true)
				# This creates a NEW RecallMemory
				
				# Apply entropy (clarity degradation)
				current_clarity = @entropy_calc.calculate_current_clarity(formation_memory)
				
				# Create RecallMemory (reinterpreted through current state)
				recall = RecallMemory.create_from_formation(formation_memory, profile)
				
				# Update reinforcement if intentional recall
				@reinforcement.reinforce(formation_memory) if intentional
				
				# Store in working memory
				tier = intentional ? :focus : :background
				@working_memory.store(recall, tier: tier)
				
				recall
			end
			
			# === REFLECTION ===
			
			# Conscious reflection updates RecallMemory
			def reflect_on_memory(recall_memory)
				# Reflection changes the memory
				reflected_content = profile.reflect_on(
					recall_memory.content,
					recall_memory.emotional_intensity
				)
				
				recall_memory.update!(
					content: reflected_content,
					last_recalled_at: Time.current,
					recall_count: recall_memory.recall_count + 1
				)
				
				# Reflection reinforces the formation
				if recall_memory.formation.present?
					@reinforcement.reinforce(recall_memory.formation)
				end
				
				# Move to focus tier
				@working_memory.promote(recall_memory.id, from_tier: :attention, to_tier: :focus)
				
				recall_memory
			end
			
			# === WORKING MEMORY MANAGEMENT ===
			
			# Get memories currently in focus
			def focus_memories
				@working_memory.tier_contents(:focus)
			end
			
			# Get memories in attention
			def attention_memories
				@working_memory.tier_contents(:attention)
			end
			
			# Get all active working memory
			def active_working_memory
				focus_memories + attention_memories
			end
			
			# Clear working memory tier
			def clear_tier(tier)
				@working_memory.clear_tier(tier)
			end
			
			# === MEMORY QUERIES ===
			
			# Get all memorable experiences
			def memorable_experiences(limit: 10)
				profile.formation_memories
					.memorable
					.by_emotional_intensity
					.limit(limit)
			end
			
			# Get recent memories
			def recent_memories(days: 7, limit: 10)
				cutoff = Time.current - days.days
				profile.formation_memories
					.where('formed_at > ?', cutoff)
					.recent
					.limit(limit)
			end
			
			# Get fading memories (low clarity)
			def fading_memories(clarity_threshold: 0.5, limit: 10)
				profile.formation_memories.select do |memory|
					@entropy_calc.calculate_current_clarity(memory) < clarity_threshold
				end.take(limit)
			end
			
			private
			
			# Search working memory for matches
			def search_working_memory(triggers, emotion)
				all_tiers = [:focus, :attention, :passive, :background]
				
				results = all_tiers.flat_map do |tier|
					@working_memory.tier_contents(tier).select do |mem_data|
						matches_triggers?(mem_data, triggers) || matches_emotion?(mem_data, emotion)
					end
				end
				
				# Hydrate from database
				memory_ids = results.map { |r| r['id'] }
				Memory.where(id: memory_ids).to_a
			end
			
			# Search RecallMemory table
			def search_recall_memories(triggers, emotion, limit)
				query = profile.recall_memories.where(memorable: true)
				
				# Filter by triggers if present
				if triggers.any?
					query = query.where("recall_triggers ?| array[:triggers]", triggers: triggers)
				end
				
				query.order(emotional_intensity: :desc, last_recalled_at: :desc)
					.limit(limit)
			end
			
			# Search FormationMemory table
			def search_formation_memories(triggers, emotion, limit)
				query = profile.formation_memories
				
				# Filter by triggers
				if triggers.any?
					query = query.where("recall_triggers ?| array[:triggers]", triggers: triggers)
				end
				
				query.order(emotional_intensity: :desc, formed_at: :desc)
					.limit(limit)
			end
			
			# Check if memory data matches triggers
			def matches_triggers?(memory_data, triggers)
				return false if triggers.empty?
				memory_triggers = memory_data['recall_triggers'] || []
				(memory_triggers & triggers).any?
			end
			
			# Check if memory data matches emotion
			def matches_emotion?(memory_data, emotion)
				return false unless emotion
				emotional_state = memory_data['emotional_state_at_formation'] || {}
				emotional_state.key?(emotion.to_s)
			end
		end
	end
end
