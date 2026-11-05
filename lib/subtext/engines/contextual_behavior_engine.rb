module Subtext
  module Engines
	# Routes all active agents through their matched BehaviorStack each tick.
	# Called by TickHandler after CollectiveEnvironment.calculate!
	module ContextualBehaviorEngine
	  module_function

	  # Resolve the BehaviorStack for a single agent and apply it.
	  def route!(agent, clock_source: nil)
		router = Subtext::Routing::ProfileBehaviorRouter.new
		result = router.route_agent(agent)

		if result.success?
		  stack        = result.value!
		  base_state   = agent.profile_state
		  effective    = stack.call(base_state.merge(agent: agent, clock_source: clock_source))
		  agent.effective_state = effective

		  state_delta = effective.reject { |k, v| base_state[k] == v }

		  Subtext::Events::EventStore.append(
			agent,
			event_type:   "behavior_stack_applied",
			payload:      {
			  agent_id:       agent.id,
			  stack_name:     stack.name,
			  state_delta:    state_delta,
			  state_snapshot: effective,
			  clock_source:   clock_source
			},
			clock_source: clock_source
		  )
		else
		  # No stack matched — effective state equals profile state
		  agent.effective_state = agent.profile_state
		end
	  end

	  # Route all agents across all registered workspaces.
	  def route_all!(clock_source: nil)
		CollectiveEnvironment.workspaces.flat_map(&:registered_agents).each do |agent|
		  route!(agent, clock_source: clock_source)
		rescue => e
		  Rails.logger.warn("[Subtext::ContextualBehaviorEngine] #{agent}: #{e.message}") if defined?(Rails)
		end
	  end
	end
  end
end
