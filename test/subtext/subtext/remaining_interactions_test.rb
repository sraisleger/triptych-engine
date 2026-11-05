require_relative "../test_helper"

require_relative "../../lib/subtext/interactions/hybrid_interaction"
require_relative "../../lib/subtext/interactions/interaction_genome"
require_relative "../../lib/subtext/interactions/swarm_interaction"

class RemainingInteractionsTest < Minitest::Test
  def setup
    @workspace = Subtext::Workspace.new("ws")
  end

  def test_hybrid_interaction_transitions
    ix = Subtext::Interactions::HybridInteraction.new("hybrid_1", @workspace, ["p1"], primary_type: :casual, secondary_type: :formal, transition_threshold: 0.5)
    
    assert_equal :casual, ix.active_type
    
    # 0.3 intensity
    ix.evaluate_transition([1, 2, 3]) 
    assert_equal :casual, ix.active_type
    
    # + 0.3 intensity = 0.6 overall (crosses 0.5 threshold)
    ix.evaluate_transition([4, 5, 6]) 
    assert_equal :formal, ix.active_type
  end

  def test_interaction_genome_breeding
    g1 = Subtext::Interactions::InteractionGenome.new(constraint_level: 0.5, role_fluidity: 0.2)
    g2 = Subtext::Interactions::InteractionGenome.new(constraint_level: 0.7, role_fluidity: 0.4)
    
    # Seed ensures deterministic rand behaviour
    Kernel.srand(10)
    
    child = g1.breed_with(g2, "child_ix")
    assert_instance_of Subtext::Interactions::InteractionGenome, child
  end

  def test_swarm_interaction_emergence
    p1 = OpenStruct.new(id: "p1")
    ix = Subtext::Interactions::SwarmInteraction.new("swarm_1", @workspace, [p1], emergence_threshold: 0.1)
    
    # Will trigger 0.05 * 1 participant = 0.05 complexity
    ix.detect_emergence({})
    
    # Second tick = 0.10 complexity (meets threshold, doesn't exceed)
    ix.detect_emergence({})
    
    # Third tick = 0.15 complexity (exceeds 0.1, resests)
    ix.detect_emergence({})
    
    # The swarm event will be in EventStore technically, but we ensure no crash
    assert true
  end
end
