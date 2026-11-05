module Subtext
  # Subtext::Agent extends Guise::Actor to inherit the full Behavioral mixin system.
  # This gives us acting_as, becomes, switching_from, traits, and profile dimensions
  # out of the box. Subtext layers spatial/dimensional physics on top.
  #
  # @example Create and register an agent
  #   workspace = Subtext::Workspace.new(:lab)
  #   agent = Subtext::Agent.new(id: "alice", workspace: workspace)
  #   workspace.register_agent(agent)
  #
  class Agent < Guise::Actor
	include Subtext::Representable

	attr_reader   :id, :profile
	attr_accessor :effective_state, :workspace

	# Default representations (from Rep integration)
	represents_as :narrative,       Subtext::Representations::Narrative
	represents_as :research,        Subtext::Representations::Research
	represents_as :system_resource, Subtext::Representations::SystemResource

	# Initialize a new agent.
	#
	# @param id [String, Symbol] unique agent identifier
	# @param name [String, nil] display name (defaults to id)
	# @param workspace [Subtext::Workspace, nil] the workspace this agent belongs to
	# @param opts [Hash] additional options passed to Guise::Actor
	def initialize(id:, name: nil, workspace: nil, **opts)
	  @workspace = workspace
	  @profile   = Subtext::Profile.new(self)
	  super(name: name || id.to_s, **opts)
	  @id = id.to_s
	end

	# The i18n locale this agent currently maps to.
	# Derived from the profile's content rating; subclasses may override.
	#
	# @return [Symbol] a locale symbol (e.g. +:en.g+, +:en.pg13+, +:en.r+)
	def expression_locale
	  return @_expression_locale if defined?(@_expression_locale)

	  rating = profile.dimension(:identity)&.content_rating
	  case rating
	  when :r     then :"en.r"
	  when :pg13  then :"en.pg13"
	  else             :"en.g"
	  end
	end

	# Override the agent's locale (e.g. for workspace region assignment).
	#
	# @param loc [Symbol] the locale to set
	# @return [Symbol] the assigned locale
	def expression_locale=(loc)
	  @_expression_locale = loc
	end

	# Current base state from profile dimensions.
	#
	# @return [Hash] aggregated state across all dimensions
	def profile_state
	  profile.state
	end

	# Rebuild PORO state from the event stream (aggregate pattern).
	#
	# @param stream [Enumerable, nil] event stream (defaults to EventStore stream for this agent)
	# @return [Subtext::Agent] self
	def rebuild_from_events(stream = nil)
	  stream ||= Subtext::Events::EventStore.stream_for(@id)
	  stream.each { |e| apply(e) }
	  self
	end

	# Apply a single persisted event to update in-memory state.
	#
	# @param event [Subtext::Events::SubtextEvent] the event to apply
	# @return [void]
	def apply(event)
	  case event.event_type
	  when "guise.agent_role_changed"
	  when "behavior_stack_applied"
		payload = event.payload.respond_to?(:with_indifferent_access) ? event.payload.with_indifferent_access : event.payload
		if payload.key?(:state_snapshot)
		  state_snapshot = payload[:state_snapshot].is_a?(Hash) ? payload[:state_snapshot] : {}
		  state_snapshot = state_snapshot.deep_symbolize_keys if state_snapshot.respond_to?(:deep_symbolize_keys)
		  @effective_state = state_snapshot
		elsif payload.key?(:last_state)
		  @effective_state = payload[:last_state]
		else
		  state_delta = payload[:state_delta].is_a?(Hash) ? payload[:state_delta] : {}
		  state_delta = state_delta.deep_symbolize_keys if state_delta.respond_to?(:deep_symbolize_keys)
		  @effective_state = (effective_state || profile_state).merge(state_delta)
		end
	  end
	end

	# Called by CollectiveEnvironment with the averaged state vector for the region.
	#
	# @param region [String] the region identifier
	# @param vector [Hash] the averaged state vector
	# @param clock_source [Symbol, nil] which clock triggered this
	# @return [void]
	def apply_collective_influence(region:, vector:, clock_source: nil)
	  return if vector.empty?

	  @effective_state = (effective_state || profile_state).merge(
		collective_influence: vector,
		collective_region:    region
	  )
	end

	# Recalculate effective state by routing through ProfileBehaviorRouter.
	#
	# @return [Hash] the new effective state
	def recalculate_effective_state!
	  router = Subtext::Routing::ProfileBehaviorRouter.new
	  result = router.route_agent(self)
	  self.effective_state = result.success? ? result.value!.call(profile_state) : profile_state
	end

	# @return [String] string representation
	def to_s = "#<Subtext::Agent id=#{@id} locale=#{expression_locale}>"
  end
end
