require_relative "../test_helper"
require_relative "../../lib/subtext/base_dimension"
require_relative "../../lib/subtext/dimensions/calculatable_dimension"
require_relative "../../lib/subtext/dimensions/calculatable/narrative_dimension"

class NarrativeDimensionTest < Minitest::Test
  class FakeProfile
    def object
      OpenStruct.new(id: "agent_456")
    end

    def state
      @state ||= {}
    end

    def invalidate_cache!(*args)
    end
  end

  def setup
    @profile = FakeProfile.new
    @dimension = Subtext::Dimensions::NarrativeDimension.new(@profile, {
      initial_position: :intro,
      arc: :hero
    })
  end

  def test_initial_story_context
    context = @dimension.story_context
    assert_equal :intro, context[:position]
    assert_equal 0.0, context[:arc_progress]
    assert_equal({}, context[:relationships])
    assert_equal({}, context[:knowledge])
    assert_equal({}, context[:emotional_state])
  end

  def test_process_story_event_updates_plot_position
    @dimension.process_story_event({ plot_point: :rising_action })
    assert_equal :rising_action, @dimension.story_context[:position]
  end

  def test_process_story_event_updates_knowledge
    @dimension.process_story_event({ 
      knowledge_gained: { topic: :the_matrix, details: "is a simulation" } 
    })
    assert_equal "is a simulation", @dimension.story_context[:knowledge][:the_matrix]
  end

  def test_process_story_event_accumulates_emotional_intensity
    @dimension.process_story_event({ emotion_shift: { type: :fear, intensity: 2 } })
    @dimension.process_story_event({ emotion_shift: { type: :fear, intensity: 3 } })
    
    assert_equal 5, @dimension.story_context[:emotional_state][:fear]
  end

  def test_process_story_event_updates_relationships
    @dimension.process_story_event({ relationship_shift: { agent_id: "agent_neo", change: 1 } })
    assert_equal 1, @dimension.story_context[:relationships]["agent_neo"]
  end

  def test_arc_progress_increases_with_story_density
    @dimension.process_story_event({ emotion_shift: { type: :bravery, intensity: 5 } })
    @dimension.process_story_event({ knowledge_gained: { topic: :guns, details: "lots of them" } })
    
    # 5 absolute emotion + 1 knowledge state = 6 total * 0.05 progress scalar = 0.3
    assert_in_delta 0.3, @dimension.story_context[:arc_progress], 0.01
  end

  def test_algorithm_returns_story_context
    alg = @dimension.config[:algorithm]
    metrics = alg.call({})
    assert_equal :intro, metrics[:position]
  end
end
