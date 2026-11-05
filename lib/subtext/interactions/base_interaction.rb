require "securerandom"

module Subtext
  module Interactions
	class BaseInteraction
	  attr_reader :interaction_id, :participants, :type, :workspace, :status, :config
	  alias_method :id, :interaction_id

	  def initialize(interaction_id = nil, workspace = nil, participants = [], type = :base, **config)
		@interaction_id = interaction_id || SecureRandom.uuid
		@workspace      = workspace
		@participants   = Array(participants)
		@type           = type
		@config         = config
		@status         = :initialized

		register_with_workspace
	  end

	  # Ordered list of lifecycle phase symbols.
	  def lifecycle_phases
		Subtext::Interactions::InteractionLifecycle::PHASES
	  end

	  def execute
		set_status!(:active)
		lifecycle = Subtext::Interactions::InteractionLifecycle.new(
		  @interaction_id,
		  @participants,
		  @type
		)
		result = lifecycle.execute
		set_status!(:completed)
		result
	  rescue => e
		set_status!(:failed)
		raise e
	  end

	  def active?      = @status == :active
	  def completed?   = @status == :completed
	  def initialized? = @status == :initialized

	  def register_with_workspace
		@workspace.register_interaction(self) if @workspace.respond_to?(:register_interaction)
	  end

	  def local_middleware_layers
		# Subclasses can return a list of middleware Layer classes (from Subtext::Layers)
		# to be injected into the BehaviorStack while this interaction is active
		[]
	  end

	  # Behavioral modifiers this interaction contributes to the middleware stack.
	  # InteractionContextLayer) reads this.
	  def behavioral_modifiers
		{}
	  end

	  protected

	  def set_status!(next_status)
		@status = next_status
		Subtext::Events::EventStore.append(
		  self,
		  event_type: "interaction_status_changed",
		  payload:    { status: next_status.to_s, participants: participants.map { |p|
 p.respond_to?(:id) ? p.id : p.to_s
    } }
		)
	  end
	end
  end
end
