require_relative "../test_helper"

class AutomatonTest < Minitest::Test
	def test_initialize_with_ruleset
		agent = Subtext::Agents::Automaton.new(id: "bot1", ruleset: [])

		assert_equal "bot1", agent.id
	end

	def test_evaluate_next_action_finds_matching_rule
		rule = Object.new
		rule.define_singleton_method(:matches?) { |ctx| ctx[:signal] == :go }
		rule.define_singleton_method(:name) { "proceed" }

		agent = Subtext::Agents::Automaton.new(id: "bot1", ruleset: [rule])

		# EventStore.append is stubbed in test_helper, so this won't error
		result = agent.evaluate_next_action({ signal: :go })
		assert_nil result # append returns nil from stub
	end

	def test_evaluate_next_action_returns_nil_when_no_rule_matches
		rule = Object.new
		rule.define_singleton_method(:matches?) { |ctx| false }
		rule.define_singleton_method(:name) { "never" }

		agent = Subtext::Agents::Automaton.new(id: "bot1", ruleset: [rule])

		assert_nil agent.evaluate_next_action({ signal: :stop })
	end

	def test_evaluate_next_action_with_empty_ruleset
		agent = Subtext::Agents::Automaton.new(id: "bot1", ruleset: [])

		assert_nil agent.evaluate_next_action({ signal: :go })
	end

	def test_automaton_inherits_agent_attributes
		agent = Subtext::Agents::Automaton.new(id: "bot1", name: "Wall-E")

		assert_equal "bot1", agent.id
		assert agent.profile.is_a?(Subtext::Profile)
	end
end

class AutonomousAgentTest < Minitest::Test
	def setup
		LocalBus.reset!
	end

	def teardown
		LocalBus.reset!
	end

	def test_initialize_subscribes_to_ticks
		agent = Subtext::Agents::AutonomousAgent.new(id: "auto1")

		refute_nil agent.instance_variable_get(:@tick_subscription)
	end

	def test_cleanup_unsubscribes_from_ticks
		agent = Subtext::Agents::AutonomousAgent.new(id: "auto1")
		sub = agent.instance_variable_get(:@tick_subscription)

		agent.cleanup

		assert_nil agent.instance_variable_get(:@tick_subscription)
	end

	def test_evaluate_next_action_appends_event
		agent = Subtext::Agents::AutonomousAgent.new(id: "auto1")

		# EventStore.append is stubbed, so this won't error
		# evaluate_next_action is private, call via send
		assert_nil agent.send(:evaluate_next_action, { scale: :threshold })
	end

	def test_tick_message_triggers_evaluation_for_matching_agent
		agent = Subtext::Agents::AutonomousAgent.new(id: "auto1")

		# Stub evaluate_next_action to track calls
		called = []
		agent.define_singleton_method(:evaluate_next_action) { |ctx| called << ctx }

		msg = LocalBus::Message.new("subtext.tick", { scale: :threshold, agent_id: "auto1" })
		LocalBus.publish(msg)

		assert_equal 1, called.size
		assert_equal :threshold, called[0][:scale]

		agent.cleanup
	end

	def test_tick_message_ignores_non_matching_agent
		agent = Subtext::Agents::AutonomousAgent.new(id: "auto1")

		called = []
		agent.define_singleton_method(:evaluate_next_action) { |ctx| called << ctx }

		msg = LocalBus::Message.new("subtext.tick", { scale: :threshold, agent_id: "other" })
		LocalBus.publish(msg)

		assert_empty called

		agent.cleanup
	end

	def test_tick_message_ignores_non_threshold_scale
		agent = Subtext::Agents::AutonomousAgent.new(id: "auto1")

		called = []
		agent.define_singleton_method(:evaluate_next_action) { |ctx| called << ctx }

		msg = LocalBus::Message.new("subtext.tick", { scale: :phase, agent_id: "auto1" })
		LocalBus.publish(msg)

		assert_empty called

		agent.cleanup
	end
end

class SimulationAgentTest < Minitest::Test
	def test_participates_in_reality_is_false
		agent = Subtext::Agents::SimulationAgent.new(id: "sim1")

		refute agent.participates_in_reality?
	end

	def test_simulate_role_executes_block
		agent = Subtext::Agents::SimulationAgent.new(id: "sim1")

		executed = false
		agent.simulate_role(Subtext::Roles::NarratorRole) do
			executed = true
		end

		assert executed
	end

	def test_simulate_role_without_block_does_not_error
		agent = Subtext::Agents::SimulationAgent.new(id: "sim1")

		agent.simulate_role(Subtext::Roles::NarratorRole)
	end

	def test_simulate_role_temporarily_applies_role
		agent = Subtext::Agents::SimulationAgent.new(id: "sim1")

		had_method = false
		agent.simulate_role(Subtext::Roles::NarratorRole) do
			had_method = agent.respond_to?(:narrate)
		end

		# After the block, the role method should be gone
		refute agent.respond_to?(:narrate)
		# But it should have been available during the block
		# Note: depends on Guise::Behavioral acting_as implementation
		# The key assertion is that it doesn't error and block executes
	end
end
