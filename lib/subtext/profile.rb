module Subtext
  # A Profile holds the dimensional state for an agent or object.
  # Each dimension contributes a slice of state (e.g. location, preferences,
  # knowledge efficiency) that is aggregated into the agent's base state.
  #
  # @example Create a profile and add a dimension
  #   profile = Subtext::Profile.new(agent)
  #   profile.add_dimension(:pref, Subtext::Dimensions::PrefDimension)
  #   profile.state  # => { pref: { ... } }
  #
  class Profile
	attr_reader :object, :dimensions, :state_cache

	# Initialize a profile for the given object.
	#
	# @param object [Object] the entity this profile describes (usually a Subtext::Agent)
	def initialize(object)
	  @object      = object
	  @dimensions  = {}
	  @state_cache = {}
	end

	# Register a dimension on this profile.
	# Accepts either a class (instantiated with +profile+ and +config+) or an instance.
	#
	# @param name [Symbol] dimension name
	# @param dimension_class_or_instance [Class, Object] the dimension class or instance
	# @param config [Hash] configuration passed to the dimension constructor
	# @return [Object] the dimension instance
	def add_dimension(name, dimension_class_or_instance, config = {})
	  dim = dimension_class_or_instance.is_a?(Class) \
		? dimension_class_or_instance.new(self, config) 
		: dimension_class_or_instance
	  @dimensions[name.to_sym] = dim
	  @state_cache.delete(name.to_sym)
	  dim
	end

	alias_method :apply_dimension, :add_dimension

	# Remove a dimension by name.
	#
	# @param name [Symbol] dimension name
	# @return [Object, nil] the removed dimension, or nil if not found
	def remove_dimension(name)
	  dim = @dimensions.delete(name.to_sym)
	  @state_cache.delete(name.to_sym)
	  dim
	end

	# Fetch a dimension by name.
	#
	# @param name [Symbol] dimension name
	# @return [Object, nil] the dimension instance, or nil if not registered
	def dimension(name)
	  @dimensions[name.to_sym]
	end

	# Aggregate current state across all dimensions.
	#
	# @return [Hash{Symbol=>Hash}] mapping of dimension name to its current state
	def state
	  @dimensions.transform_values(&:current_state)
	end

	# Flush the state cache when a dimension changes.
	#
	# @param dim_name [Symbol, nil] specific dimension to invalidate, or all if nil
	# @return [void]
	def invalidate_cache!(dim_name = nil)
	  dim_name ? @state_cache.delete(dim_name.to_sym) : @state_cache.clear
	end
  end
end
