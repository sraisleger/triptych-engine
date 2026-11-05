module Subtext
  module Layers
	class RoleOverlayLayer < BaseLayer
	  attr_reader :agent, :roles

	  def initialize(agent: nil, roles: [], **opts)
		super(**opts)
		@agent = agent
		@roles = roles
	  end

	  protected

	  def transform(state)
		active = resolved_roles
		return state if active.empty?

		result = state.dup
		result[:active_roles] = []

		active.each do |role|
		  modifiers = role.respond_to?(:state_modifiers) ? role.state_modifiers : {}
		  modifiers.each do |key, value|
			result[key] = value.is_a?(Numeric) && result[key].is_a?(Numeric) ?
			  result[key] * value : value
		  end
		  result[:active_roles] << role_label(role)
		end

		result
	  end

	  private

	  def resolved_roles
		role_list = Array(@roles).dup

		if @agent&.respond_to?(:profile)
		  roles_dim = @agent.profile.dimension(:roles)
		  if roles_dim&.respond_to?(:active_roles)
			role_list = roles_dim.active_roles + role_list
		  end
		end

		role_list.uniq
	  end

	  def role_label(role)
		role.respond_to?(:name) ? role.name.split("::").last : role.to_s
	  end
	end
  end
end
