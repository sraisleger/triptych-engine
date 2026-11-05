module Subtext
	module Interactions
		class SwarmInteraction < Subtext::Interactions::BaseInteraction
			attr_reader :swarm_rules, :emergence_threshold, :complexity_level
			def initialize(interaction_id, workspace, participants = [], **config)
				super(interaction_id, workspace, participants, :swarm, **config)
				@swarm_rules         = Array(config[:swarm_rules])
				@emergence_threshold = config.fetch(:emergence_threshold, 0.8)
				@complexity_level    = 0.0
			end
			
			def detect_emergence(tick_msg)
				# Calculate complexity from participant actions this tick
				@complexity_level += (participants.size * 0.05)
				
				if @complexity_level > @emergence_threshold
					spawn_higher_order_behavior
					@complexity_level = 0.0 # reset after spawning
				end
			end

			private

			def spawn_higher_order_behavior
				Subtext::Events::EventStore.append(
					"subtext.system",
					event_type: "swarm_emergence_detected",
					payload: { interaction_id: @interaction_id, participants: participants.map(&:id) }
				)
			end
		end
	end
end
