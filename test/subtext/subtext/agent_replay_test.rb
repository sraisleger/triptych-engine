require_relative "../test_helper"

class AgentReplayTest < Minitest::Test
	Event = Struct.new(:event_type, :payload)

	def test_behavior_stack_applied_merges_state_delta
		agent = Subtext::Agent.new(id: "a-1")
		agent.effective_state = { baseline: 1 }

		event = Event.new("behavior_stack_applied", { "state_delta" => { "focus_modifier" => 1.2 } })
		agent.apply(event)

		assert_equal 1, agent.effective_state[:baseline]
		assert_equal 1.2, agent.effective_state[:focus_modifier]
	end

	def test_behavior_stack_applied_prefers_last_state_snapshot
		agent = Subtext::Agent.new(id: "a-2")
		agent.effective_state = { baseline: 1 }

		event = Event.new("behavior_stack_applied", { "last_state" => { "resolved" => true } })
		agent.apply(event)

		assert_equal({ "resolved" => true }, agent.effective_state)
	end
end
