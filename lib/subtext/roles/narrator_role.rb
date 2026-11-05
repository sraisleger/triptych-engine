module Subtext
	module Roles
		module NarratorRole
			include InteractionRole
			
			def observed_events
				@observed_events ||= []
			end
			
			def observe_event(event)
				@observed_events ||= []
				@observed_events << event
			end
			
			def narrate(content)
				event = { type: :narration, content: content, at: current_time }
				observe_event(event)
				Subtext::Events::EventStore.append(
					self,
					event_type: "narration",
					payload:    event
				)
				content
			end
			
			def set_scene(description)
				observe_event({ type: :scene, description: description, at: current_time })
				description
			end
			
			def clear_observations!
				@observed_events = []
			end
			
			private
			
			def current_time
				defined?(Time.current) ? Time.current : Time.now
			end
		end
	end
end
