module Subtext
	module Routing
		# Specializes BehavioralRouter for profile-level routing.
		# Converts an agent's expression_locale (i18n dot-path) to a Rez URI
		# and resolves the matching BehaviorStack.
		class ProfileBehaviorRouter < BehavioralRouter
			# Route an agent by its current expression locale.
			# Falls back to explicit +path+ if provided, then to agent's locale.
			def route_agent(agent, path: nil)
				target = path || agent.expression_locale.to_s.gsub(":", ".").delete_prefix("en.")
				route(target, agent: agent)
			end

			# Convenience: accepts path as positional arg (matches demo script API).
			def route(path_or_agent, path_arg = nil, context = {})
				case path_or_agent
				when String
					super(path_or_agent, context)
				else
					# path_or_agent = agent object
					target = path_arg || path_or_agent.expression_locale.to_s.delete_prefix("en.")
					super(target, context.merge(agent: path_or_agent))
				end
			end
		end
	end
end
