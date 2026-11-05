require_relative "../test_helper"

class TemporalInteractionTest < Minitest::Test
	def setup
		LocalBus.reset!
	end

	def teardown
		LocalBus.reset!
	end

	def test_initialize_with_checkpoints
		checkpoints = [{ time: 10, name: "first" }, { time: 20, name: "second" }]
		interaction = Subtext::Interactions::TemporalInteraction.new(
			"temp1", nil, [], checkpoints: checkpoints
		)

		assert_equal "temp1", interaction.interaction_id
		assert_equal :temporal, interaction.type
		assert_equal 2, interaction.checkpoints.size
	end

	def test_initialize_with_duration
		interaction = Subtext::Interactions::TemporalInteraction.new(
			"temp2", nil, [], duration: 100
		)

		assert_equal 100, interaction.duration
	end

	def test_cleanup_unsubscribes_all_checkpoints
		checkpoints = [{ time: 10, name: "first" }, { time: 20, name: "second" }]
		interaction = Subtext::Interactions::TemporalInteraction.new(
			"temp3", nil, [], checkpoints: checkpoints
		)

		interaction.cleanup

		assert_empty interaction.checkpoint_subscriptions
	end

	def test_checkpoint_evaluates_when_time_reached
		agent = Subtext::Agent.new(id: "a1")
		checkpoints = [{ time: 5, name: "checkpoint1", evaluated: false }]
		interaction = Subtext::Interactions::TemporalInteraction.new(
			"temp4", nil, [agent], checkpoints: checkpoints
		)

		msg = LocalBus::Message.new("subtext.tick", { at: 10 })
		LocalBus.publish(msg)

		assert interaction.checkpoints[0][:evaluated]

		interaction.cleanup
	end

	def test_checkpoint_does_not_evaluate_before_time
		agent = Subtext::Agent.new(id: "a1")
		checkpoints = [{ time: 50, name: "future", evaluated: false }]
		interaction = Subtext::Interactions::TemporalInteraction.new(
			"temp5", nil, [agent], checkpoints: checkpoints
		)

		msg = LocalBus::Message.new("subtext.tick", { at: 10 })
		LocalBus.publish(msg)

		refute checkpoints[0][:evaluated]

		interaction.cleanup
	end

	def test_checkpoint_evaluates_only_once
		agent = Subtext::Agent.new(id: "a1")
		checkpoints = [{ time: 5, name: "once", evaluated: false }]
		interaction = Subtext::Interactions::TemporalInteraction.new(
			"temp6", nil, [agent], checkpoints: checkpoints
		)

		msg = LocalBus::Message.new("subtext.tick", { at: 10 })
		LocalBus.publish(msg)
		LocalBus.publish(msg)

		assert interaction.checkpoints[0][:evaluated]

		interaction.cleanup
	end

	def test_inherits_base_interaction_attributes
		interaction = Subtext::Interactions::TemporalInteraction.new(
			"temp7", nil, []
		)

		assert interaction.is_a?(Subtext::Interactions::BaseInteraction)
		assert_equal :initialized, interaction.status
	end
end

class ReflectiveInteractionTest < Minitest::Test
	def test_initialize
		interaction = Subtext::Interactions::ReflectiveInteraction.new(
			"ref1", nil, []
		)

		assert_equal "ref1", interaction.interaction_id
		assert_equal :reflective, interaction.type
	end

	def test_self_optimize_processes_participants
		agent = Subtext::Agent.new(id: "a1")
		interaction = Subtext::Interactions::ReflectiveInteraction.new(
			"ref2", nil, [agent]
		)

		# EventStore.append is stubbed, so this won't error
		interaction.self_optimize
	end

	def test_self_optimize_with_no_participants
		interaction = Subtext::Interactions::ReflectiveInteraction.new(
			"ref3", nil, []
		)

		interaction.self_optimize
	end

	def test_inherits_base_interaction
		interaction = Subtext::Interactions::ReflectiveInteraction.new(
			"ref4", nil, []
		)

		assert interaction.is_a?(Subtext::Interactions::BaseInteraction)
	end

	def test_self_optimize_adjusts_pref_dimension
		agent = Subtext::Agent.new(id: "a1")
		pref_dim = Object.new
		called = []
		pref_dim.define_singleton_method(:set_preference) { |key, val, source| called << [key, val, source] }
		agent.profile.define_singleton_method(:dimension) { |name| name == :pref ? pref_dim : nil }

		interaction = Subtext::Interactions::ReflectiveInteraction.new(
			"ref5", nil, [agent]
		)

		interaction.self_optimize

		assert_equal 1, called.size
		assert_equal :caution, called[0][0]
		assert_in_delta 1.2, called[0][1]
		assert_equal :reflective_optimization, called[0][2]
	end
end

class SwarmInteractionTest < Minitest::Test
	def test_initialize
		interaction = Subtext::Interactions::SwarmInteraction.new(
			"swarm1", nil, []
		)

		assert_equal "swarm1", interaction.interaction_id
		assert_equal :swarm, interaction.type
		assert_equal 0.0, interaction.complexity_level
	end

	def test_initialize_with_custom_threshold
		interaction = Subtext::Interactions::SwarmInteraction.new(
			"swarm2", nil, [], emergence_threshold: 0.5
		)

		assert_in_delta 0.5, interaction.emergence_threshold
	end

	def test_detect_emergence_accumulates_complexity
		agent = Subtext::Agent.new(id: "a1")
		interaction = Subtext::Interactions::SwarmInteraction.new(
			"swarm3", nil, [agent], emergence_threshold: 10.0
		)

		interaction.detect_emergence(nil)
		assert interaction.complexity_level > 0
	end

	def test_detect_emergence_resets_after_threshold
		agents = Array.new(20) { |i| Subtext::Agent.new(id: "a#{i}") }
		interaction = Subtext::Interactions::SwarmInteraction.new(
			"swarm4", nil, agents, emergence_threshold: 0.5
		)

		interaction.detect_emergence(nil)
		assert_in_delta 0.0, interaction.complexity_level
	end

	def test_inherits_base_interaction
		interaction = Subtext::Interactions::SwarmInteraction.new(
			"swarm5", nil, []
		)

		assert interaction.is_a?(Subtext::Interactions::BaseInteraction)
	end

	def test_detect_emergence_with_multiple_ticks
		agent = Subtext::Agent.new(id: "a1")
		interaction = Subtext::Interactions::SwarmInteraction.new(
			"swarm6", nil, [agent, agent], emergence_threshold: 5.0
		)

		# Each tick adds participants.size * 0.05 = 0.1
		interaction.detect_emergence(nil)
		first_level = interaction.complexity_level
		interaction.detect_emergence(nil)

		assert interaction.complexity_level > first_level
	end
end

class HybridInteractionTest < Minitest::Test
	def test_initialize
		interaction = Subtext::Interactions::HybridInteraction.new(
			"hyb1", nil, [],
			primary_type: :casual,
			secondary_type: :formal,
			transition_threshold: 5.0
		)

		assert_equal "hyb1", interaction.interaction_id
		assert_equal :hybrid, interaction.type
		assert_equal :casual, interaction.active_type
	end

	def test_evaluate_transition_accumulates_intensity
		interaction = Subtext::Interactions::HybridInteraction.new(
			"hyb2", nil, [],
			primary_type: :casual,
			secondary_type: :formal,
			transition_threshold: 5.0
		)

		interaction.evaluate_transition([1, 2, 3])

		assert_equal :casual, interaction.active_type
	end

	def test_transition_to_secondary_when_threshold_exceeded
		interaction = Subtext::Interactions::HybridInteraction.new(
			"hyb3", nil, [],
			primary_type: :casual,
			secondary_type: :formal,
			transition_threshold: 0.5
		)

		interaction.evaluate_transition([1, 2, 3, 4, 5, 6])

		assert_equal :formal, interaction.active_type
	end

	def test_transition_only_happens_once
		interaction = Subtext::Interactions::HybridInteraction.new(
			"hyb4", nil, [],
			primary_type: :casual,
			secondary_type: :formal,
			transition_threshold: 0.5
		)

		interaction.evaluate_transition([1, 2, 3, 4, 5, 6])
		assert_equal :formal, interaction.active_type

		interaction.evaluate_transition([1, 2, 3, 4, 5, 6])
		assert_equal :formal, interaction.active_type
	end

	def test_inherits_base_interaction
		interaction = Subtext::Interactions::HybridInteraction.new(
			"hyb5", nil, [],
			primary_type: :a,
			secondary_type: :b,
			transition_threshold: 1.0
		)

		assert interaction.is_a?(Subtext::Interactions::BaseInteraction)
	end
end
