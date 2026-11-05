module Subtext
  module Roles
	module InteractionRole
	  def interaction_context
		profile.dimension(:interaction_aware)&.current_state || {}
	  end

	  def interaction_modifiers
		interaction_context.fetch(:modifiers, {})
	  end

	  def in_interaction?
		return false unless workspace&.respond_to?(:active_interactions)
		workspace.active_interactions.any? do |i|
		  i.respond_to?(:participants) && i.participants.include?(self)
		end
	  end

	  def active_interactions
		return [] unless workspace&.respond_to?(:active_interactions)
		workspace.active_interactions.select do |i|
		  i.respond_to?(:participants) && i.participants.include?(self)
		end
	  end
	end
  end
end
