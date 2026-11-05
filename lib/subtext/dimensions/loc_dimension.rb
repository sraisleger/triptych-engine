module Subtext
  module Dimensions
	class LocDimension < Subtext::BaseDimension
	  def initialize(profile, config = {})
		super
		@current_space        = nil
		@resource_allocations = {}
		@capacity_limits      = config[:limits] || {}
	  end

	  def enter_space(space)
		previous = current_state
		leave_current_space if @current_space
		@current_space = space
		space.register_occupant(profile.object) if space.respond_to?(:register_occupant)
		emit_state_change!(previous: previous, current: current_state)
	  end

	  def leave_current_space
		@current_space.remove_occupant(profile.object) if @current_space.respond_to?(:remove_occupant)
		@current_space = nil
	  end

	  def resource_usage
		{
		  memory:      calculate_memory_usage,
		  cpu_cycles:  @resource_allocations[:cpu_cycles] || 0,
		  connections: active_connections.count
		}
	  end

	  def within_capacity?
		resource_usage.all? { |type, usage| usage <= (@capacity_limits[type] || Float::INFINITY) }
	  end

	  def current_state
		{
		  current_space:  @current_space.respond_to?(:name) ? @current_space.name : @current_space,
		  resource_usage: resource_usage,
		  limits:         @capacity_limits.dup
		}
	  end

	  private

	  def calculate_memory_usage
		# Placeholder — in reality, query actual process memory or abstract metric
		@resource_allocations[:memory] || 0
	  end

	  def active_connections
		@resource_allocations[:connections] || []
	  end
	end
  end
end
