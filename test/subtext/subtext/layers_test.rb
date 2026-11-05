require_relative "../test_helper"

class CollectiveInfluenceLayerTest < Minitest::Test
	def test_no_neighbors_returns_state_unchanged
		layer = Subtext::Layers::CollectiveInfluenceLayer.new(neighbors: [])
		state = { focus_modifier: 1.0 }

		assert_equal state, layer.call(state)
	end

	def test_blends_numeric_state_with_neighbor_averages
		neighbor1 = { focus_modifier: 2.0, creativity: 1.5 }
		neighbor2 = { focus_modifier: 4.0, creativity: 0.5 }
		neighbor1.define_singleton_method(:effective_state) { neighbor1 }
		neighbor2.define_singleton_method(:effective_state) { neighbor2 }

		layer = Subtext::Layers::CollectiveInfluenceLayer.new(neighbors: [neighbor1, neighbor2], scope: "lab")
		result = layer.call({ focus_modifier: 1.0, creativity: 1.0 })

		blend = [2 * 0.05, 0.3].min
		expected_focus = 1.0 * (1.0 - blend) + 3.0 * blend
		expected_creativity = 1.0 * (1.0 - blend) + 1.0 * blend

		assert_in_delta expected_focus, result[:focus_modifier]
		assert_in_delta expected_creativity, result[:creativity]
		assert_equal blend, result[:collective_influence_factor]
		assert_equal "lab", result[:collective_scope]
	end

	def test_blend_factor_capped_at_max
		neighbors = Array.new(10) { { focus_modifier: 5.0 } }
		neighbors.each { |n| n.define_singleton_method(:effective_state) { n } }

		layer = Subtext::Layers::CollectiveInfluenceLayer.new(neighbors: neighbors)
		result = layer.call({ focus_modifier: 1.0 })

		assert_equal 0.3, result[:collective_influence_factor]
	end

	def test_non_numeric_state_keys_not_blended
		neighbor = { name: "test", focus_modifier: 2.0 }
		neighbor.define_singleton_method(:effective_state) { neighbor }

		layer = Subtext::Layers::CollectiveInfluenceLayer.new(neighbors: [neighbor])
		result = layer.call({ name: "agent", focus_modifier: 1.0 })

		assert_equal "agent", result[:name]
	end
end

class EnvironmentalPressureLayerTest < Minitest::Test
	def test_applies_resource_pressure_from_workspace
		workspace = FakeWorkspace.new
		workspace.environmental_effects = { temperature: 0.8 }
		agent = Object.new
		workspace.agents_in_region_list = [agent]

		layer = Subtext::Layers::EnvironmentalPressureLayer.new(workspace: workspace)
		result = layer.call({ region: "lab" })

		assert_equal 0.8, result[:temperature]
	end

	def test_averages_existing_state_with_environmental_effects
		workspace = FakeWorkspace.new
		workspace.environmental_effects = { temperature: 0.8 }
		agent = Object.new
		workspace.agents_in_region_list = [agent]

		layer = Subtext::Layers::EnvironmentalPressureLayer.new(workspace: workspace)
		result = layer.call({ region: "lab", temperature: 0.4 })

		assert_in_delta 0.6, result[:temperature]
	end

	def test_applies_density_noise_above_threshold
		workspace = FakeWorkspace.new
		workspace.registered_agents_list = Array.new(10) { Object.new }
		relationship_index = FakeRelationshipIndex.new(density: 10)

		layer = Subtext::Layers::EnvironmentalPressureLayer.new(
			workspace: workspace,
			relationship_index: relationship_index
		)
		result = layer.call({ region: "lab", noise_level: 0.1, focus_modifier: 1.0 })

		assert result[:noise_level] > 0.1
		assert result[:focus_modifier] < 1.0
		assert_equal 10, result[:agent_density]
	end

	def test_no_density_noise_below_threshold
		workspace = FakeWorkspace.new
		workspace.registered_agents_list = Array.new(3) { Object.new }
		relationship_index = FakeRelationshipIndex.new(density: 3)

		layer = Subtext::Layers::EnvironmentalPressureLayer.new(
			workspace: workspace,
			relationship_index: relationship_index
		)
		result = layer.call({ region: "lab", noise_level: 0.1, focus_modifier: 1.0 })

		assert_equal 0.1, result[:noise_level]
		refute result.key?(:agent_density)
	end

	def test_no_workspace_returns_state_with_dup
		layer = Subtext::Layers::EnvironmentalPressureLayer.new
		state = { noise_level: 0.1 }

		result = layer.call(state)
		assert_equal state, result
		refute_equal state.object_id, result.object_id
	end

	class FakeWorkspace
		attr_accessor :environmental_effects, :agents_in_region_list, :registered_agents_list

		def initialize
			@environmental_effects = {}
			@agents_in_region_list = []
			@registered_agents_list = []
		end

		def agents_in_region(_region)
			agents_in_region_list
		end

		def registered_agents
			registered_agents_list
		end

		def environmental_effects_for(_agent)
			environmental_effects
		end
	end

	class FakeRelationshipIndex
		attr_reader :density

		def initialize(density:)
			@density = density
		end

		def agent_density(_region, _agents)
			@density
		end
	end
end

class FocusAmplifierLayerTest < Minitest::Test
	def test_amplifies_focus_when_noise_below_threshold
		layer = Subtext::Layers::FocusAmplifierLayer.new
		result = layer.call({ noise_level: 0.1, focus_modifier: 1.0, concentration: 0.5, distraction_resistance: 0.8 })

		assert_in_delta 1.4, result[:focus_modifier]
		assert_in_delta 0.7, result[:concentration]
		assert_in_delta 1.12, result[:distraction_resistance]
		assert result[:focus_amplified]
	end

	def test_does_not_amplify_when_noise_above_threshold
		layer = Subtext::Layers::FocusAmplifierLayer.new
		state = { noise_level: 0.5, focus_modifier: 1.0 }

		assert_equal state, layer.call(state)
	end

	def test_uses_defaults_for_missing_state_keys
		layer = Subtext::Layers::FocusAmplifierLayer.new
		result = layer.call({ noise_level: 0.0 })

		assert_in_delta 1.4, result[:focus_modifier]
		assert_in_delta 1.4, result[:concentration]
		assert_in_delta 1.4, result[:distraction_resistance]
	end

	def test_custom_amplification_factor
		layer = Subtext::Layers::FocusAmplifierLayer.new(amplification: 2.0)
		result = layer.call({ noise_level: 0.1, focus_modifier: 1.0 })

		assert_in_delta 2.0, result[:focus_modifier]
	end
end

class ConstraintRelaxationLayerTest < Minitest::Test
	def test_relaxes_constraint_based_on_penalty
		cuffs = Object.new
		cuffs.define_singleton_method(:penalty_multiplier) { 0.4 }
		profile = Object.new
		profile.define_singleton_method(:dimension) { |name| name == :cuffs ? cuffs : nil }
		agent = Object.new
		agent.define_singleton_method(:profile) { profile }

		layer = Subtext::Layers::ConstraintRelaxationLayer.new(agent: agent)
		result = layer.call({ constraint_level: 1.0 })

		expected_relaxed = [1.0 * (1.0 - 0.4 * 0.5), 0.05].max
		assert_in_delta expected_relaxed, result[:constraint_level]
		assert_equal 0.4, result[:cuffs_penalty_applied]
		assert_in_delta (1.0 - expected_relaxed).clamp(0, 1), result[:effective_freedom]
	end

	def test_returns_state_unchanged_when_no_penalty
		profile = Object.new
		profile.define_singleton_method(:dimension) { |_name| nil }
		agent = Object.new
		agent.define_singleton_method(:profile) { profile }

		layer = Subtext::Layers::ConstraintRelaxationLayer.new(agent: agent)
		state = { constraint_level: 1.0 }

		assert_equal state, layer.call(state)
	end

	def test_returns_state_unchanged_when_no_agent
		layer = Subtext::Layers::ConstraintRelaxationLayer.new
		state = { constraint_level: 1.0 }

		assert_equal state, layer.call(state)
	end

	def test_minimum_constraint_level_floor
		cuffs = Object.new
		cuffs.define_singleton_method(:penalty_multiplier) { 0.9 }
		profile = Object.new
		profile.define_singleton_method(:dimension) { |name| name == :cuffs ? cuffs : nil }
		agent = Object.new
		agent.define_singleton_method(:profile) { profile }

		layer = Subtext::Layers::ConstraintRelaxationLayer.new(agent: agent)
		result = layer.call({ constraint_level: 0.05 })

		assert_equal 0.05, result[:constraint_level]
	end
end

class CreativityAmplifierLayerTest < Minitest::Test
	def test_amplifies_in_sandbox_mode
		layer = Subtext::Layers::CreativityAmplifierLayer.new
		result = layer.call({ sandbox_mode: true, creativity_modifier: 1.0, constraint_level: 1.0, exploration_modifier: 0.5 })

		assert_in_delta 1.5, result[:creativity_modifier]
		assert_in_delta 0.6, result[:constraint_level]
		assert_in_delta 0.75, result[:exploration_modifier]
		assert result[:creativity_amplified]
	end

	def test_amplifies_in_simulation_context
		layer = Subtext::Layers::CreativityAmplifierLayer.new
		result = layer.call({ interaction_type: :simulation, creativity_modifier: 1.0, constraint_level: 0.8, exploration_modifier: 1.0 })

		assert result[:creativity_amplified]
	end

	def test_amplifies_in_dream_state_context
		layer = Subtext::Layers::CreativityAmplifierLayer.new
		result = layer.call({ interaction_type: :dream_state, creativity_modifier: 1.0 })

		assert result[:creativity_amplified]
	end

	def test_does_not_amplify_in_normal_context
		layer = Subtext::Layers::CreativityAmplifierLayer.new
		state = { interaction_type: :normal, creativity_modifier: 1.0 }

		assert_equal state, layer.call(state)
	end

	def test_custom_amplification_factor
		layer = Subtext::Layers::CreativityAmplifierLayer.new(amplification: 2.0)
		result = layer.call({ sandbox_mode: true, creativity_modifier: 1.0 })

		assert_in_delta 2.0, result[:creativity_modifier]
	end
end

class InteractionContextLayerTest < Minitest::Test
	def test_applies_interaction_modifiers
		agent = Object.new

		interaction = Object.new
		interaction.define_singleton_method(:participants) { [agent] }
		interaction.define_singleton_method(:state_modifiers) { { focus_modifier: 1.5, engagement: 2.0 } }
		interaction.define_singleton_method(:interaction_type) { :collaboration }

		workspace = Object.new
		workspace.define_singleton_method(:active_interactions) { [interaction] }

		agent.define_singleton_method(:workspace) { workspace }

		layer = Subtext::Layers::InteractionContextLayer.new(agent: agent)
		result = layer.call({ focus_modifier: 1.0, engagement: 1.0 })

		assert_in_delta 1.5, result[:focus_modifier]
		assert_in_delta 2.0, result[:engagement]
		assert_equal 1, result[:active_interaction_count]
		assert_equal :collaboration, result[:interaction_type]
	end

	def test_returns_state_unchanged_when_no_interactions
		workspace = Object.new
		workspace.define_singleton_method(:active_interactions) { [] }

		agent = Object.new
		agent.define_singleton_method(:workspace) { workspace }

		layer = Subtext::Layers::InteractionContextLayer.new(agent: agent)
		state = { focus_modifier: 1.0 }

		assert_equal state, layer.call(state)
	end

	def test_returns_state_unchanged_when_no_agent
		layer = Subtext::Layers::InteractionContextLayer.new
		state = { focus_modifier: 1.0 }

		assert_equal state, layer.call(state)
	end

	def test_non_numeric_modifier_replaces_value
		agent = Object.new

		interaction = Object.new
		interaction.define_singleton_method(:participants) { [agent] }
		interaction.define_singleton_method(:state_modifiers) { { mode: "collaborative" } }

		workspace = Object.new
		workspace.define_singleton_method(:active_interactions) { [interaction] }

		agent.define_singleton_method(:workspace) { workspace }

		layer = Subtext::Layers::InteractionContextLayer.new(agent: agent)
		result = layer.call({ mode: "solo" })

		assert_equal "collaborative", result[:mode]
	end
end

class RoleOverlayLayerTest < Minitest::Test
	def test_applies_role_state_modifiers
		role = Object.new
		role.define_singleton_method(:state_modifiers) { { focus_modifier: 1.3, creativity: 1.5 } }
		role.define_singleton_method(:name) { "Subtext::Roles::NarratorRole" }

		layer = Subtext::Layers::RoleOverlayLayer.new(roles: [role])
		result = layer.call({ focus_modifier: 1.0, creativity: 1.0 })

		assert_in_delta 1.3, result[:focus_modifier]
		assert_in_delta 1.5, result[:creativity]
		assert_equal ["NarratorRole"], result[:active_roles]
	end

	def test_multiplies_numeric_modifiers
		role = Object.new
		role.define_singleton_method(:state_modifiers) { { focus_modifier: 1.5 } }
		role.define_singleton_method(:name) { "TestRole" }

		layer = Subtext::Layers::RoleOverlayLayer.new(roles: [role])
		result = layer.call({ focus_modifier: 2.0 })

		assert_in_delta 3.0, result[:focus_modifier]
	end

	def test_returns_state_unchanged_when_no_roles
		layer = Subtext::Layers::RoleOverlayLayer.new(roles: [])
		state = { focus_modifier: 1.0 }

		assert_equal state, layer.call(state)
	end

	def test_pulls_roles_from_agent_profile
		roles_dim = Object.new
		roles_dim.define_singleton_method(:active_roles) { [] }

		profile = Object.new
		profile.define_singleton_method(:dimension) { |name| name == :roles ? roles_dim : nil }

		agent = Object.new
		agent.define_singleton_method(:profile) { profile }

		role = Object.new
		role.define_singleton_method(:state_modifiers) { { focus_modifier: 1.2 } }
		role.define_singleton_method(:name) { "ExplicitRole" }

		layer = Subtext::Layers::RoleOverlayLayer.new(agent: agent, roles: [role])
		result = layer.call({ focus_modifier: 1.0 })

		assert_in_delta 1.2, result[:focus_modifier]
		assert_equal ["ExplicitRole"], result[:active_roles]
	end

	def test_role_label_falls_back_to_to_s
		role = Object.new
		role.define_singleton_method(:state_modifiers) { {} }
		role.define_singleton_method(:to_s) { "CustomRole" }

		layer = Subtext::Layers::RoleOverlayLayer.new(roles: [role])
		result = layer.call({})

		assert_equal ["CustomRole"], result[:active_roles]
	end
end
