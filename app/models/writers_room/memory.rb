module WritersRoom
	class Memory < ApplicationRecord
		# Single Table Inheritance base class
		self.inheritance_column = 'type'
		
		# Associations
		belongs_to :character_profile
		belongs_to :source, polymorphic: true, optional: true
		belongs_to :parent_memory, class_name: 'Memory', optional: true
		has_many :child_memories, class_name: 'Memory', foreign_key: :parent_memory_id, dependent: :nullify
		
		# Tagging support (requires acts-as-taggable-on gem)
		acts_as_taggable_on :tags              # General tags
		acts_as_taggable_on :topics            # Hierarchical topic taxonomy
		acts_as_taggable_on :narrative_contexts # Story-specific tags
		
		# Validations
		validates :content, presence: true
		validates :clarity, inclusion: { in: 0.0..1.0 }
		validates :reinforcement, inclusion: { in: 0.0..10.0 }
		validates :emotional_intensity, inclusion: { in: 0.0..10.0 }
		validates :formed_at, presence: true
		
		# Scopes
		scope :memorable, -> { where(memorable: true) }
		scope :recent, -> { order(formed_at: :desc) }
		scope :by_emotional_intensity, -> { order(emotional_intensity: :desc) }
		scope :frequently_recalled, -> { where('recall_count > ?', 3).order(recall_count: :desc) }
		
		# Callbacks
		before_validation :set_formed_at, on: :create
		
		# === CORE METHODS ===
		
		# Can this memory be accessed by the character?
		def accessible_to_character?
			true  # Override in MetaMemory, EventMemory
		end
		
		# Calculate current clarity with entropy
		def current_clarity
			return clarity unless formed_at
			
			calculator = EntropyCalculator.new(character_profile)
			calculator.calculate_current_clarity(self)
		end
		
		# Calculate entrainment (resistance to decay)
		def entrainment
			tracker = ReinforcementTracker.new(character_profile)
			tracker.calculate_entrainment(self)
		end
		
		# Time since last recall (or formation if never recalled)
		def time_since_recall
			reference_time = last_recalled_at || formed_at
			Time.current - reference_time
		end
		
		# Days since last recall
		def days_since_recall
			time_since_recall / 1.day
		end
		
		# Is this memory fresh (recently formed or recalled)?
		def fresh?(threshold_days: 7)
			days_since_recall < threshold_days
		end
		
		# Is this memory fading (low clarity)?
		def fading?
			current_clarity < 0.5
		end
		
		# Trigger keywords as array
		def trigger_keywords
			(recall_triggers || []).map(&:to_s)
		end
		
		# Check if memory matches triggers
		def matches_triggers?(keywords)
			return false if keywords.empty?
			trigger_keywords.any? { |t| keywords.any? { |k| t.downcase.include?(k.downcase) } }
		end
		
		# Serialize for Redis/JSON
		def to_working_memory
			{
				id: id,
				type: type,
				content: content,
				context: context,
				clarity: current_clarity,
				emotional_intensity: emotional_intensity,
				recall_triggers: recall_triggers,
				formed_at: formed_at.iso8601,
				memorable: memorable
			}
		end
		
		private
		
		def set_formed_at
			self.formed_at ||= Time.current
		end
	end
end
