module Subtext
  module Engines
	# Calculates region-scoped collective effects for all agents sharing a region.
	# Called once per tick by TickHandler.
	module CollectiveEnvironment
	  module_function

	  def workspaces_mutex
		@workspaces_mutex ||= Mutex.new
	  end

	  # Registry of live workspaces. Workspaces self-register on init.
	  def workspaces
		workspaces_mutex.synchronize do
		  @workspaces ||= []
		end
	  end

	  def register_workspace(ws)
		workspaces_mutex.synchronize do
		  @workspaces ||= []
		  @workspaces << ws unless @workspaces.include?(ws)
		end
	  end

	  def calculate!(clock_source: nil)
		workspaces.dup.each do |ws|
		  calculate_for_workspace(ws, clock_source: clock_source)
		end
	  end

	  private

	  def calculate_for_workspace(workspace, clock_source: nil)
		agents_by_region = group_by_region(workspace.registered_agents)

		agents_by_region.each do |region, agents|
		  next if agents.empty?

		  collective_vector = compute_collective_vector(agents)

		  agents.each do |agent|
			apply_collective_to_agent(agent, collective_vector, region, clock_source)
		  end
		end
	  end

	  def group_by_region(agents)
		agents.group_by { |a| a.expression_locale.to_s }
	  end

	  def compute_collective_vector(agents)
		return {} if agents.empty?

		states = agents.map(&:effective_state).compact
		return {} if states.empty?

		keys = states.flat_map(&:keys).uniq
		keys.each_with_object({}) do |key, vec|
		  values = states.filter_map { |s| s[key] }.grep(Numeric)
		  vec[key] = values.sum.to_f / values.size unless values.empty?
		end
	  end

	  def apply_collective_to_agent(agent, vector, region, clock_source)
		return unless agent.respond_to?(:apply_collective_influence)

		agent.apply_collective_influence(
		  region:       region,
		  vector:       vector,
		  clock_source: clock_source
		)
	  end
	end
  end
end
