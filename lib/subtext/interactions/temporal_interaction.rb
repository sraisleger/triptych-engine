module Subtext
	module Interactions
		class TemporalInteraction < Subtext::Interactions::BaseInteraction
			attr_reader :duration, :checkpoints, :checkpoint_subscriptions
			def initialize(interaction_id, workspace, participants = [], **config)
				super(interaction_id, workspace, participants, :temporal, **config)
				@duration       = config[:duration]
				@checkpoints    = Array(config[:checkpoints]).map(&:dup)
				@temporal_state = {}
				@checkpoint_subscriptions = []
				schedule_checkpoints
			end

			def cleanup
				@checkpoint_subscriptions.each { |sub| LocalBus.unsubscribe(sub) }
				@checkpoint_subscriptions.clear
			end
			
			def schedule_checkpoints
				@checkpoints.each do |checkpoint|
					# Simulated scheduler — in real app, might use Solid Queue or TickBus delay
					sub = LocalBus.subscribe("subtext.tick") do |msg|
						if msg.data[:at] >= checkpoint[:time] && !checkpoint[:evaluated]
							evaluate_checkpoint(checkpoint)
							checkpoint[:evaluated] = true
						end
					end
					@checkpoint_subscriptions << sub
				end
			end
			
			private

			def evaluate_checkpoint(checkpoint)
				# Push historic reverberation hooks into profile state
				participants.each do |agent|
					if agent.respond_to?(:profile)
						# Simplistic reflection trigger
						Subtext::Events::EventStore.append(
							"subtext.events",
							event_type: "temporal_checkpoint_reached",
							payload: { agent_id: agent.id, checkpoint: checkpoint[:name] }
						)
					end
				end
			end
		end
	end
end
