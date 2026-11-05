module Subtext
	module Dimensions
		# Accumulates behavioral modifiers based on recent interaction phases.
		class InteractionAwareDimension < Subtext::BaseDimension
			def initialize(profile, config = {})
				super
				@modifiers = {}
				@history = []
			end

			def handle_interaction_phase(phase, interaction_type = nil)
				previous = current_state

				interaction_key = interaction_type.respond_to?(:name) ? interaction_type.name : interaction_type.to_s
				
				@modifiers[interaction_key] ||= {}
				@modifiers[interaction_key][:last_phase] = phase
				@modifiers[interaction_key][:active]     = (phase != :closing && phase != :finalization)

				@history << { interaction: interaction_key, phase: phase, at: Time.current }
				@history.shift if @history.size > 20 # cap history

				emit_state_change!(previous: previous, current: current_state)
			end

			def current_state
				{
					active_interactions: @modifiers.select { |_, m| m[:active] }.keys,
					modifiers:           @modifiers.dup
				}
			end
		end
	end
end
