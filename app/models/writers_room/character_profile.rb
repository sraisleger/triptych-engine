module WritersRoom
	class CharacterProfile < ApplicationRecord
		belongs_to :character
		belongs_to :personality_card, optional: true
		
		# Memory associations
		has_many :memories, class_name: 'Memory', dependent: :destroy
		has_many :formation_memories, -> { where(type: 'WritersRoom::Memory::FormationMemory') }, class_name: 'Memory::FormationMemory'
		has_many :recall_memories, -> { where(type: 'WritersRoom::Memory::RecallMemory') }, class_name: 'Memory::RecallMemory'
		has_many :event_memories, -> { where(type: 'WritersRoom::Memory::EventMemory') }, class_name: 'Memory::EventMemory'
		
		# JSON field accessors with defaults
		attribute :subtext, :json, default: {}
		attribute :constitution, :json, default: {}
		attribute :psychological_state, :json, default: {}
		attribute :core_traits, :json, default: []
		attribute :activity_feed, :json, default: []
		attribute :evolution_history, :json, default: []
		attribute :arc_milestones, :json, default: []
		
		# Validations
		validates :character_id, uniqueness: true
		
		# Initialize psychological state with defaults
		after_initialize :set_default_psychological_state, if: :new_record?
		
		# Arc types
		ARC_TYPES = %w[
			redemption fall coming_of_age disillusionment
			corruption enlightenment transformation stasis
		].freeze
		
		validates :arc_type, inclusion: { in: ARC_TYPES }, allow_nil: true
		
		# === PSYCHOLOGICAL STATE ===
		
		def set_default_psychological_state
			self.psychological_state ||= {
				'cynicism' => 5.0,
				'hope' => 5.0,
				'anxiety' => 5.0,
				'confidence' => 5.0,
				'trust' => 5.0,
				'exhaustion' => 5.0,
				'emotional_openness' => 5.0,
				'last_updated' => Time.current.iso8601
			}
		end
		
		# Get current value of a psychological metric
		def state_value(metric)
			psychological_state.dig(metric.to_s) || 5.0
		end
		
		# Update a psychological metric
		def update_state(metric, delta, event_description = nil)
			current = state_value(metric)
			new_value = [[current + delta, 0.0].max, 10.0].min  # Clamp 0-10
			
			self.psychological_state[metric.to_s] = new_value
			self.psychological_state['last_updated'] = Time.current.iso8601
			
			# Record evolution
			record_evolution(
				change_type: 'state_change',
				from: { metric => current },
				to: { metric => new_value },
				trigger: event_description
			)
			
			save
		end
		
		# === MEMORY & ACTIVITY ===
		
		# Add experience to activity feed
		def add_experience(scene:, summary:, emotional_impact: {}, memorable: false, recall_triggers: [])
			experience = {
				'timestamp' => Time.current.iso8601,
				'event_type' => 'scene_participation',
				'scene_id' => scene.id,
				'scene_name' => scene.name,
				'summary' => summary,
				'emotional_impact' => emotional_impact,
				'memorable' => memorable,
				'recall_triggers' => recall_triggers
			}
			
			self.activity_feed = (activity_feed || []) + [experience]
			
			# Apply emotional impact to psychological state
			emotional_impact.each do |metric, delta|
				update_state(metric, delta, "Scene: #{scene.name}")
			end
			
			save
		end
		
		# Recall relevant memories for current situation
		def recall_memories(situation_keywords: [], emotion: nil, limit: 3)
			return [] unless activity_feed.present?
			
			# Filter to memorable experiences
			memorable = activity_feed.select { |exp| exp['memorable'] == true }
			
			# Score by relevance
			scored_memories = memorable.map do |memory|
				score = 0
				
				# Check recall triggers
				if memory['recall_triggers']
					situation_keywords.each do |keyword|
						if memory['recall_triggers'].any? { |trigger| trigger.downcase.include?(keyword.downcase) }
							score += 2
						end
					end
				end
				
				# Check summary
				situation_keywords.each do |keyword|
					score += 1 if memory['summary']&.downcase&.include?(keyword.downcase)
				end
				
				# Emotion match
				if emotion && memory['emotional_impact']
					score += 1 if memory['emotional_impact'].key?(emotion.to_s)
				end
				
				{ memory: memory, score: score }
			end
			
			# Return top matches
			scored_memories.select { |m| m[:score] > 0 }
				.sort_by { |m| -m[:score] }
				.take(limit)
				.map { |m| m[:memory] }
		end
		
		# === EVOLUTION TRACKING ===
		
		def record_evolution(change_type:, from:, to:, trigger:, narrative_beat: nil)
			evolution = {
				'timestamp' => Time.current.iso8601,
				'change_type' => change_type,
				'from' => from,
				'to' => to,
				'trigger' => trigger,
				'narrative_beat' => narrative_beat
			}
			
			self.evolution_history = (evolution_history || []) + [evolution]
		end
		
		# === ARC PROGRESS ===
		
		def advance_arc(amount, milestone = nil)
			self.arc_progress = [[arc_progress + amount, 0.0].max, 1.0].min
			
			if milestone
				self.arc_milestones = (arc_milestones || []) + [{
					'progress' => arc_progress,
					'milestone' => milestone,
					'timestamp' => Time.current.iso8601
				}]
			end
			
			save
		end
		
		# === CONSTITUTION ===
		
		# Track promise keeping/breaking
		def test_promise(promise, kept:, context: nil)
			key = kept ? 'promises_kept' : 'promises_broken'
			promises = constitution[key] || []
			
			promises << {
				'promise' => promise,
				'tested_at' => Time.current.iso8601,
				'context' => context
			}
			
			self.constitution[key] = promises
			
			# Affect psychological state
			if kept
				update_state('trust', 0.2, "Kept promise: #{promise}")
				update_state('confidence', 0.1)
			else
				update_state('trust', -0.3, "Broke promise: #{promise}")
				update_state('anxiety', 0.2)
			end
			
			save
		end
		
		# Track hypocrisy
		def note_hypocrisy(says:, does:, context: nil)
			hypocrisies = constitution['hypocrisies'] || []
			
			hypocrisies << {
				'says' => says,
				'does' => does,
				'context' => context,
				'timestamp' => Time.current.iso8601
			}
			
			self.constitution['hypocrisies'] = hypocrisies
			save
		end
		
		# === PROMPT GENERATION ===
		
		# Generate enhanced system prompt with profile data
		def to_system_prompt(include_memories: false, situation: nil)
			parts = []
			
			# Start with personality card if available
			if personality_card
				parts << personality_card.to_prompt
			end
			
			# Add core traits (immutable)
			if core_traits.present? && core_traits.any?
				parts << "\nCore traits (who you fundamentally are):"
				core_traits.each { |trait| parts << "- #{trait}" }
			end
			
			# Add current psychological state
			parts << "\nCurrent psychological state:"
			%w[cynicism hope trust confidence anxiety exhaustion].each do |metric|
				value = state_value(metric)
				parts << "- #{metric.capitalize}: #{value.round(1)}/10"
			end
			
			# Add relevant subtext
			if subtext.present?
				if subtext['fears']&.any?
					parts << "\nDeep fears:"
					subtext['fears'].take(2).each { |fear| parts << "- #{fear}" }
				end
				
				if subtext['desires']&.any?
					parts << "\nCore desires:"
					subtext['desires'].take(2).each { |desire| parts << "- #{desire}" }
				end
			end
			
			# Add constitution highlights
			if constitution.present?
				if constitution['core_values']&.any?
					parts << "\nCore values:"
					constitution['core_values'].take(3).each { |value| parts << "- #{value}" }
				end
			end
			
			# Add relevant memories
			if include_memories && situation
				memories = recall_memories(situation_keywords: [situation], limit: 2)
				if memories.any?
					parts << "\nRelevant past experiences:"
					memories.each do |memory|
						parts << "- #{memory['summary']}"
					end
				end
			end
			
			parts.join("\n")
		end
		
		# === MEMORY INTERPRETATION ===
		
		# Interpret event through psychological filters — returns descriptive context for prompt layer
		def interpret_event(event_content)
			filters = []

			if state_value('cynicism') > 7.0
				filters << "You tend to view others' actions with suspicion and assume hidden motives."
			end

			if state_value('anxiety') > 7.0
				filters << "You perceive threats as more immediate and severe than they may be."
			end

			if constitution['core_values']&.include?("Trust no one")
				filters << "You interpret friendliness as a potential manipulation tactic."
			end

			{ content: event_content, psychological_filters: filters }
		end

		# Reinterpret memory through current state — returns descriptive context
		def reinterpret_memory(original_content, original_clarity, formed_at)
			filters = []

			if state_value('cynicism') > 7.0 && original_content.match?(/help|support|kind/i)
				filters << "You now doubt the sincerity of past kindness you received."
			end

			{ content: original_content, clarity: original_clarity, psychological_filters: filters }
		end

		# Reflect on memory (conscious processing) — returns descriptive context
		def reflect_on(content, emotional_intensity)
			filters = []

			if state_value('hope') < 3.0
				filters << "Your current hopelessness colors how you remember this event."
			end

			{ content: content, psychological_filters: filters }
		end

		# === SUBTEXT INTEGRATION ===

		def sync_from_subtext!(subtext_effective_state)
			return unless subtext_effective_state.present?
			metrics = %w[cynicism hope trust confidence anxiety exhaustion emotional_openness]
			new_state = psychological_state.dup
			metrics.each do |metric|
				key = metric.to_sym
				if subtext_effective_state.key?(key)
					new_state[metric] = subtext_effective_state[key].to_f.clamp(0.0, 10.0)
				end
			end
			new_state['last_updated'] = Time.current.iso8601
			record_evolution(
				change_type: 'subtext_sync',
				from: psychological_state.except('last_updated'),
				to: new_state.except('last_updated'),
				trigger: 'Subtext behavioral simulation sync'
			)
			update!(psychological_state: new_state)
		end

		def cuff_rules
			rules = []
			constitution.each do |key, value|
				case key
				when 'core_values'
					Array(value).each { |val| rules << CuffRule.new("value:#{val}", "Upholds: #{val}", 'value', val) }
				when 'beliefs'
					Array(value).each { |belief| rules << CuffRule.new("belief:#{belief}", "Believes: #{belief}", 'belief', belief) }
				when 'boundaries'
					Array(value).each { |b| rules << CuffRule.new("boundary:#{b}", "Won't cross: #{b}", 'boundary', b) }
				end
			end
			rules
		end

		def update_arc_progress(progress)
			self.arc_progress = [[progress, 0.0].max, 1.0].min
			save!
		end

		def psychological_state_before_scene
			psychological_state
		end
	end
end
