module Subtext
  module Layers
	class EnvironmentalPressureLayer < BaseLayer
	  DENSITY_THRESHOLD = 5
	  MAX_NOISE_CONTRIBUTION = 0.5

	  attr_reader :workspace, :relationship_index

	  def initialize(workspace: nil, relationship_index: nil, **opts)
		super(**opts)
		@workspace          = workspace
		@relationship_index = relationship_index
	  end

	  protected

	  def transform(state)
		result = state.dup
		apply_resource_pressure!(result)
		apply_density_noise!(result)
		result
	  end

	  private

	  def apply_resource_pressure!(state)
		workspace = state[:workspace] || @workspace
		return unless workspace

		region = state[:region]&.to_s || ""
		agents = workspace.respond_to?(:agents_in_region) ? workspace.agents_in_region(region) : []
		return if agents.empty?

		agents.each do |agent|
		  effects = workspace.environmental_effects_for(agent)
		  effects.each do |key, value|
			existing = state[key]
			state[key] = existing ? ((existing + value) / 2.0) : value
		  end
		end
	  end

	  def apply_density_noise!(state)
		workspace = state[:workspace] || @workspace
		relationship_index = state[:relationship_index] || @relationship_index
		return unless relationship_index && workspace

		region = state[:region]&.to_s || ""
		all_agents = workspace.respond_to?(:registered_agents) ? workspace.registered_agents : []
		density = relationship_index.agent_density(region, all_agents)

		return unless density > DENSITY_THRESHOLD

		noise = ((density - DENSITY_THRESHOLD) * 0.05).clamp(0, MAX_NOISE_CONTRIBUTION)
		state[:noise_level]      = (state[:noise_level].to_f + noise).clamp(0, 1)
		state[:focus_modifier]   = ((state[:focus_modifier] || 1.0) * (1.0 - noise)).clamp(0.1, 2.0)
		state[:agent_density]    = density
	  end
	end
  end
end
