module Subtext
  module Interactions
	# Wraps interaction execution in defined lifecycle phases.
	# Emits TickBus events to drive the PhaseClock.
	class InteractionLifecycle
	  PHASES = [ :setup, :preparation, :production, :postprocess, :evaluation, :finalization, :closing ].freeze

	  attr_reader :interaction_id, :participants, :interaction_type

	  def initialize(interaction_id, participants, interaction_type)
		@interaction_id   = interaction_id
		@participants     = Array(participants)
		@interaction_type = interaction_type
		@phase            = :setup
		@stats            = {}
	  end

	  def execute
		PHASES.each do |phase|
		  @phase = phase
		  result = execute_phase(phase)
		  @stats[phase] = result

		  break if should_terminate?(result)
		end

		# Emit final completion vent event
		Subtext::Events::EventStore.append(
		  "subtext.system",
		  event_type: "interaction_completed",
		  payload: { interaction_id: @interaction_id, stats: @stats }
		)
	  end

	  private

	  def execute_phase(phase)
		dimension_results = {}
		
		begin
		  # 1. Notify all participant dimensions
		  @participants.each do |agent|
			next unless agent.respond_to?(:profile)
			agent_id = agent.respond_to?(:id) ? agent.id : agent.to_s
			agent.profile.dimensions.each_value do |dimension|
			  if dimension.respond_to?(:handle_interaction_phase)
				res = dimension.handle_interaction_phase(phase, @interaction_type)
				dimension_results[agent_id] ||= []
				dimension_results[agent_id] << res
			  end
			end
		  end
		rescue StandardError => e
		  return { status: :fatal, error: e.message, phase: phase }
		end

		# 2. Publish LocalBus event to drive PhaseClock
		payload = {
		  interaction_id: @interaction_id,
		  phase:          phase,
		  participants:   @participants.map { |p| p.respond_to?(:id) ? p.id : p.to_s },
		  results:        dimension_results
		}

		begin
		  if defined?(LocalBus::Message)
			LocalBus.publish(LocalBus::Message.new(
			  "subtext.events.interaction_phase_changed",
			  timeout: 5,
			  **payload
			))
		  else
			LocalBus.publish("subtext.events.interaction_phase_changed", payload)
		  end
		rescue ArgumentError
		  LocalBus.publish("subtext.events.interaction_phase_changed", payload)
		end

		{ status: :ok, completed_at: Time.current, dimensions_processed: dimension_results }
	  end

	  def should_terminate?(phase_result)
		phase_result.is_a?(Hash) && phase_result[:status] == :fatal
	  end
	end
  end
end
