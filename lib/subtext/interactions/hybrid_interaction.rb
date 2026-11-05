module Subtext
	module Interactions
		# Transitions gracefully between two different interaction types 
		# based on threshold logic (e.g., CasualChat -> FormalNegotiation)
		class HybridInteraction < Subtext::Interactions::BaseInteraction
			attr_reader :current_phase, :intensity

			def initialize(interaction_id, workspace, participants = [], **config)
				super(interaction_id, workspace, participants, :hybrid, **config)
				@primary_type = config[:primary_type]
				@secondary_type = config[:secondary_type]
				@transition_threshold = config[:transition_threshold]
				@reverse_threshold = transition_threshold * 0.5
				@current_phase = :primary
				@intensity = 0.0
			end

			def evaluate_transition(events_this_tick)
				@intensity += events_this_tick.size * 0.1

				if @current_phase == :primary && @intensity > @transition_threshold
					transition_to(:secondary)
				elsif @current_phase == :secondary && @intensity < @reverse_threshold
					transition_to(:primary)
				end
			end

			def active_type
				@current_phase == :primary ? @primary_type : @secondary_type
			end

			private

			def transition_to(new_phase)
				from_type = active_type
				@current_phase = new_phase

				Subtext::Events::EventStore.append(
					"subtext.system",
					event_type: "hybrid_interaction_transition",
					payload: {
						interaction_id: @interaction_id,
						from: from_type,
						to: active_type
					}
				)
			end
		end
	end
end
