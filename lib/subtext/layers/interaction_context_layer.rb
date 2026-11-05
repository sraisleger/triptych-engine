module Subtext
  module Layers
	class InteractionContextLayer < BaseLayer
	  attr_reader :agent

	  def initialize(agent: nil, **opts)
		super(**opts)
		@agent = agent
	  end

	  protected

	  def transform(state)
		interactions = agent_interactions
		return state if interactions.empty?

		result = state.dup
		result[:active_interaction_count] = interactions.size

		interactions.each do |interaction|
		  modifiers = interaction.respond_to?(:state_modifiers) ? interaction.state_modifiers : {}
		  modifiers.each do |key, value|
			result[key] = value.is_a?(Numeric) && result[key].is_a?(Numeric) ?
			  result[key] * value : value
		  end

		  if interaction.respond_to?(:interaction_type)
			result[:interaction_type] = interaction.interaction_type
		  end
		end

		result
	  end

	  private

	  def agent_interactions
		return [] unless @agent&.workspace&.respond_to?(:active_interactions)

		@agent.workspace.active_interactions.select do |i|
		  i.respond_to?(:participants) && i.participants.include?(@agent)
		end
	  end
	end
  end
end
