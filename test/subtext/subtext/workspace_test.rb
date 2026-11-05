require_relative "../test_helper"

class WorkspaceTest < Minitest::Test
	def setup
		LocalBus.reset!
		Subtext::Engines::CollectiveEnvironment.instance_variable_set(:@workspaces, []) if Subtext::Engines::CollectiveEnvironment.instance_variable_defined?(:@workspaces)
	end

	def teardown
		LocalBus.reset!
		Subtext::Engines::CollectiveEnvironment.instance_variable_set(:@workspaces, []) if Subtext::Engines::CollectiveEnvironment.instance_variable_defined?(:@workspaces)
	end

	def test_initialize_defaults_clock
		ws = Subtext::Workspace.new("test")

		assert_equal "test", ws.name
		assert_equal({}, ws.config)
		refute_nil ws.clock
	end

	def test_initialize_with_custom_clock
		clock = Subtext::Clocks::SystemClock.new
		ws = Subtext::Workspace.new("test", {}, clock: clock)

		assert_equal clock, ws.clock
	end

	def test_initialize_with_config_resource_pools
		ws = Subtext::Workspace.new("test", { resource_pools: { cpu: 10 } })

		assert_equal({ cpu: 10 }, ws.config.fetch(:resource_pools))
	end

	def test_register_agent_stores_agent
		ws = Subtext::Workspace.new("test")
		agent = Subtext::Agent.new(id: "a1")

		ws.register_agent(agent)

		assert_equal 1, ws.registered_agents.size
		assert_equal agent, ws.registered_agents.first
	end

	def test_register_agent_sets_workspace_on_agent
		ws = Subtext::Workspace.new("test")
		agent = Subtext::Agent.new(id: "a1")

		ws.register_agent(agent)

		assert_equal ws, agent.workspace
	end

	def test_register_agent_returns_agent
		ws = Subtext::Workspace.new("test")
		agent = Subtext::Agent.new(id: "a1")

		assert_equal agent, ws.register_agent(agent)
	end

	def test_registered_agents_returns_values
		ws = Subtext::Workspace.new("test")
		agent1 = Subtext::Agent.new(id: "a1")
		agent2 = Subtext::Agent.new(id: "a2")
		ws.register_agent(agent1)
		ws.register_agent(agent2)

		assert_equal 2, ws.registered_agents.size
		assert_includes ws.registered_agents, agent1
		assert_includes ws.registered_agents, agent2
	end

	def test_agents_in_region_filters_by_locale_prefix
		ws = Subtext::Workspace.new("test")
		agent1 = Subtext::Agent.new(id: "a1")
		agent1.expression_locale = "workspace.lab"
		agent2 = Subtext::Agent.new(id: "a2")
		agent2.expression_locale = "workspace.office"
		ws.register_agent(agent1)
		ws.register_agent(agent2)

		lab_agents = ws.agents_in_region("workspace.lab")
		assert_equal 1, lab_agents.size
		assert_equal agent1, lab_agents.first
	end

	def test_agents_in_region_empty_for_no_match
		ws = Subtext::Workspace.new("test")

		assert_empty ws.agents_in_region("nonexistent")
	end

	def test_register_interaction_with_id
		ws = Subtext::Workspace.new("test")
		interaction = Object.new
		interaction.define_singleton_method(:id) { "int1" }
		interaction.define_singleton_method(:active?) { true }

		ws.register_interaction(interaction)

		assert_equal 1, ws.active_interactions.size
	end

	def test_register_interaction_with_interaction_id
		ws = Subtext::Workspace.new("test")
		interaction = Object.new
		interaction.define_singleton_method(:interaction_id) { "int2" }
		interaction.define_singleton_method(:active?) { true }

		ws.register_interaction(interaction)

		assert_equal 1, ws.active_interactions.size
	end

	def test_active_interactions_filters_inactive
		ws = Subtext::Workspace.new("test")
		active = Object.new
		active.define_singleton_method(:id) { "a" }
		active.define_singleton_method(:active?) { true }
		inactive = Object.new
		inactive.define_singleton_method(:id) { "i" }
		inactive.define_singleton_method(:active?) { false }

		ws.register_interaction(active)
		ws.register_interaction(inactive)

		assert_equal 1, ws.active_interactions.size
	end

	def test_active_interactions_defaults_to_active_when_no_active_method
		ws = Subtext::Workspace.new("test")
		interaction = Object.new
		interaction.define_singleton_method(:id) { "x" }

		ws.register_interaction(interaction)

		assert_equal 1, ws.active_interactions.size
	end

	def test_tick_with_clock_tick_method
		clock = Object.new
		ticked = []
		clock.define_singleton_method(:tick!) { ticked << true }
		ws = Subtext::Workspace.new("test", {}, clock: clock)

		ws.tick!
		assert_equal 1, ticked.size
	end

	def test_tick_with_clock_publishes_to_tickbus
		ws = Subtext::Workspace.new("test", {}, clock: nil)
		published = []
		sub = LocalBus.subscribe("subtext.tick") { |msg| published << msg }

		ws.tick!

		assert_equal 1, published.size
		assert_equal "subtext.tick", published[0].topic

		LocalBus.unsubscribe(sub)
	end

	def test_environmental_effects_for_agent_with_resource_usage
		ws = Subtext::Workspace.new("test", { resource_pools: { cpu: 100.0 } })
		agent = Subtext::Agent.new(id: "a1")
		loc_dim = Object.new
		loc_dim.define_singleton_method(:current_state) { { resource_usage: { cpu: 50.0 } } }
		agent.profile.define_singleton_method(:dimension) { |name| name == :loc ? loc_dim : nil }

		effects = ws.environmental_effects_for(agent)

		assert_in_delta 0.5, effects["cpu_pressure"]
		assert_in_delta 0.75, effects["cpu_efficiency"]
	end

	def test_environmental_effects_for_agent_no_resource_usage
		ws = Subtext::Workspace.new("test")
		agent = Subtext::Agent.new(id: "a1")
		loc_dim = Object.new
		loc_dim.define_singleton_method(:current_state) { {} }
		agent.profile.define_singleton_method(:dimension) { |name| name == :loc ? loc_dim : nil }

		effects = ws.environmental_effects_for(agent)

		assert_empty effects
	end

	def test_environmental_effects_for_agent_no_loc_dimension
		ws = Subtext::Workspace.new("test")
		agent = Subtext::Agent.new(id: "a1")
		agent.profile.define_singleton_method(:dimension) { |_name| nil }

		effects = ws.environmental_effects_for(agent)

		assert_empty effects
	end

	def test_environmental_effects_unlimited_capacity
		ws = Subtext::Workspace.new("test")
		agent = Subtext::Agent.new(id: "a1")
		loc_dim = Object.new
		loc_dim.define_singleton_method(:current_state) { { resource_usage: { memory: 100.0 } } }
		agent.profile.define_singleton_method(:dimension) { |name| name == :loc ? loc_dim : nil }

		effects = ws.environmental_effects_for(agent)

		# With no resource pool, cap = Infinity, pressure = 100/Infinity = 0
		assert_in_delta 0.0, effects["memory_pressure"]
		assert_in_delta 1.0, effects["memory_efficiency"]
	end

end
