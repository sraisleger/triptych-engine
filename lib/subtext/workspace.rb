require "securerandom"

module Subtext
  # A workspace is the top-level container for agents, interactions, and
  # resource pools. It manages agent registration, interaction lifecycle,
  # environmental effects, and clock-driven tick orchestration.
  #
  # @example Create a workspace and register an agent
  #   workspace = Subtext::Workspace.new(:lab, { resource_pools: { memory: 100 } })
  #   agent = Subtext::Agent.new(id: "alice")
  #   workspace.register_agent(agent)
  #
  class Workspace
	attr_reader :name, :config, :clock

	# Initialize a new workspace.
	#
	# @param name [String, Symbol] workspace name
	# @param config [Hash] configuration options
	# @option config [Hash] :resource_pools ({}) resource capacity limits
	# @param clock [Subtext::Clocks::BaseClock, nil] clock instance (defaults to registry :system)
	def initialize(name, config = {}, clock: nil)
	  @name                = name
	  @config              = config
	  @registered_agents   = {}
	  @interaction_registry = {}
	  @resource_pools = config.fetch(:resource_pools, {})

	  @clock = clock || Subtext::Clocks::ClockRegistry.resolve(:system)
	  @clock ||= Subtext::Clocks::SystemClock.new

	  Subtext::Engines::CollectiveEnvironment.register_workspace(self)
	end

	# Register an agent with this workspace.
	# Sets the agent's workspace and appends a registration event.
	#
	# @param agent [Subtext::Agent] the agent to register
	# @return [Subtext::Agent] the registered agent
	def register_agent(agent)
	  agent.workspace = self if agent.respond_to?(:workspace=)
	  @registered_agents[agent.id] = agent
	  Subtext::Events::EventStore.append(
		agent,
		event_type: "agent_registered",
		payload:    { workspace: @name }
	  )
	  agent
	end

	# Map an application object (e.g. a User model) to a Subtext agent
	# using the FileSystemMapper for i18n namespace resolution.
	#
	# @param object [Object] the application object (must respond to +id+ and +class.name+)
	# @param file_path [String, nil] optional file path for namespace mapping
	# @return [Subtext::Agent] the registered agent
	def register_application_agent(object, file_path: nil)
	  file_path ||= object.class.name.underscore.split("/").join("/") + ".rb"
	  mapper = Subtext::I18n::FileSystemMapper.new(Rails.root) if defined?(Rails)
	  mapper ||= Subtext::I18n::FileSystemMapper.new(Dir.pwd)

	  ns = mapper.path_to_namespace(file_path)

	  agent = Subtext::Agent.new(
		id:        "#{object.class.name.downcase}_#{object.id}",
		name:      object.respond_to?(:email) ? object.email : object.to_s,
		workspace: self
	  )
	  agent.expression_locale = ns

	  register_agent(agent)
	end

	# @return [Array<Subtext::Agent>] all registered agents
	def registered_agents
	  @registered_agents.values
	end

	# Remove an agent from this workspace.
	# Appends a deregistration event if the agent was found.
	#
	# @param agent_id [String] the agent's id
	# @return [Subtext::Agent, nil] the removed agent, or nil if not found
	def deregister_agent(agent_id)
	  agent = @registered_agents.delete(agent_id)
	  Subtext::Events::EventStore.append(
		agent_id.to_s,
		event_type: "agent_deregistered",
		payload:    { workspace: @name }
	  ) if agent
	  agent
	end

	# @param dot_path [String] region prefix (e.g. "workspace.lab.zones")
	# @return [Array<Subtext::Agent>] agents whose expression_locale starts with the prefix
	def agents_in_region(dot_path)
	  registered_agents.select { |a| a.expression_locale.to_s.start_with?(dot_path) }
	end

	# Register an interaction spawned within this workspace.
	#
	# @param interaction [Subtext::Interactions::BaseInteraction] the interaction to register
	# @return [void]
	def register_interaction(interaction)
	  key = if interaction.respond_to?(:id)
		interaction.id
	  elsif interaction.respond_to?(:interaction_id)
		interaction.interaction_id
	  else
		SecureRandom.uuid
	  end
	  @interaction_registry[key] = interaction
	end

	# @return [Array<Subtext::Interactions::BaseInteraction>] interactions that are currently active
	def active_interactions
	  @interaction_registry.values.select do |interaction|
		interaction.respond_to?(:active?) ? interaction.active? : true
	  end
	end

	# Remove an interaction from this workspace.
	# Calls +cleanup+ on the interaction if available.
	#
	# @param interaction_id [String] the interaction's id
	# @return [Subtext::Interactions::BaseInteraction, nil] the removed interaction, or nil if not found
	def deregister_interaction(interaction_id)
	  interaction = @interaction_registry.delete(interaction_id)
	  interaction.cleanup if interaction.respond_to?(:cleanup)
	  interaction
	end

	# Manually fire a single tick using the workspace clock.
	#
	# @param context [Hash] additional tick context
	# @return [void]
	def tick!(context = {})
	  @clock.respond_to?(:tick!) ? @clock.tick! : Subtext::TickBus.publish_tick!(context.merge(workspace: @name))
	end

	# Calculate environmental capacity pressure effects for an agent.
	#
	# @param agent [Subtext::Agent] the agent to evaluate
	# @return [Hash] pressure and efficiency metrics per resource
	def environmental_effects_for(agent)
	  capacity_pressure = {}
	  agent_usage = agent.profile.dimension(:loc)&.current_state&.fetch(:resource_usage, {}) || {}

	  agent_usage.each do |resource, usage|
		cap = @resource_pools[resource] || Float::INFINITY
		pressure = usage.to_f / cap
		capacity_pressure["#{resource}_pressure"]    = pressure.clamp(0, 1)
		capacity_pressure["#{resource}_efficiency"]  = [ 1.0 - (pressure * 0.5), 0.1 ].max
	  end

	  capacity_pressure
	end
  end
end
