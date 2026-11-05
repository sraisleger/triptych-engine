require "securerandom"

module Subtext
	module Interactions
		# A macro-interaction that can spawn and orchestrate child interactions
		class EcosystemInteraction < Subtext::Interactions::BaseInteraction
			attr_reader :child_interactions

			def initialize(interaction_id, workspace, participants = [], **config)
				super(interaction_id, workspace, participants, :ecosystem, **config)
				@child_interactions = []
			end

			def spawn_child(child_type, subset_participants)
				child_id = "#{interaction_id}_child_#{SecureRandom.hex(4)}"
				child = Subtext::Interactions::BaseInteraction.new(
					child_id,
					@workspace,
					subset_participants,
					child_type
				)
				@child_interactions << child
				child.register_with_workspace

				Subtext::Events::EventStore.append(
					"subtext.system",
					event_type: "ecosystem_child_spawned",
					payload: { parent: interaction_id, child: child_id, type: child_type }
				)
				child
			end

			def bubble_event(event)
				Subtext::Events::EventStore.append(
					"subtext.system",
					event_type: "ecosystem_event_bubbled",
					payload: { parent: interaction_id, event: event }
				)
				@child_interactions.each do |child|
					next if child.id == event[:source_child_id]
					child.handle_parent_event(event) if child.respond_to?(:handle_parent_event)
				end
			end
		end
	end
end
