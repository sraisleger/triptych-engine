module Subtext
  module Dimensions
	class NarrativeDimension < Subtext::Dimensions::CalculatableDimension
	  def initialize(profile, config = {})
		super(profile, {
		  algorithm:  config[:algorithm] || ->(state) { story_context },
		  depends_on: [ :identity, :environmental ],
		  frequency:  :on_interaction
		})

		@story_position  = config[:initial_position] || :exposition
		@character_arc   = config[:arc] || :flat
		@knowledge_state = {}
		@emotional_state = {}
		@narrative_relationships = {}
	  end

	  def story_context
		{
		  position:        @story_position,
		  arc_progress:    calculate_arc_progress,
		  relationships:   narrative_relationships,
		  knowledge:       @knowledge_state.dup,
		  emotional_state: @emotional_state.dup
		}
	  end

	  def process_story_event(event)
		update_position(event)
		update_knowledge(event)
		update_emotional_state(event)
		update_relationships(event)
		recalculate! if respond_to?(:recalculate!)
	  end

	  private

	  def calculate_arc_progress
		# Arc progress loosely mapped to accumulated emotion & knowledge shifts, maxing at 1.0
		progress = (@knowledge_state.size + @emotional_state.values.map(&:abs).sum) * 0.05
		[progress, 1.0].min
	  end

	  attr_reader :narrative_relationships

	  def update_position(event)
		if event[:plot_point]
		  @story_position = event[:plot_point]
		end
	  end

	  def update_knowledge(event)
		if event[:knowledge_gained]
		  topic = event[:knowledge_gained][:topic]
		  @knowledge_state[topic] = event[:knowledge_gained][:details]
		end
	  end

	  def update_emotional_state(event)
		if event[:emotion_shift]
		  emotion = event[:emotion_shift][:type]
		  intensity = event[:emotion_shift][:intensity] || 1
		  
		  @emotional_state[emotion] ||= 0
		  @emotional_state[emotion] += intensity
		end
	  end

	  def update_relationships(event)
		if event[:relationship_shift]
		  agent_id = event[:relationship_shift][:agent_id]
		  change = event[:relationship_shift][:change] || 0
		  
		  @narrative_relationships[agent_id] ||= 0
		  @narrative_relationships[agent_id] += change
		end
	  end
	end
  end
end
