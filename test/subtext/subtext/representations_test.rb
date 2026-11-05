require_relative "../test_helper"

class RepresentationsTest < Minitest::Test
  def test_context_stack_initialization
    stack = Subtext::Representations::ContextStack.new
    assert_equal 0, stack.depth
  end

  def test_group_context
    group = Subtext::Representations::GroupContext.new(["p1", "p2"])
    assert_equal 2, group.size
    assert_equal ["p1", "p2"], group.agents
  end

  def test_narrative
    agent = OpenStruct.new(id: "agent_456")
    narrative = Subtext::Representations::Narrative.new(agent, { character_name: "Neo", role: :hero })
    assert_equal "Neo", narrative.speak("Hello")[:character]
    assert_equal :hero, narrative.instance_variable_get(:@narrative_role)
  end

  def test_observer_proxy
    agent = OpenStruct.new(id: "agent_789")
    narrative = Subtext::Representations::Narrative.new(agent)
    proxy = Subtext::Representations::ObserverProxy.new(narrative, :analyst)
    assert_equal :analyst, proxy.observer
    assert_equal narrative, proxy.representation
  end

  def test_system_resource
    agent = OpenStruct.new(id: "agent_000")
    res = Subtext::Representations::SystemResource.new(agent, { factor: 1.0 })
    assert_equal agent, res.source
  end
end
