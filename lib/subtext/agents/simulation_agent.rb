module Subtext
	module Agents
		class SimulationAgent < Subtext::Agent
			attr_accessor :batch_id, :phase
			# Simulation agents can have an individual id or a batch id. Simulated agents may have a single LLM determining the response for  many agents simultaneously. (as long as they are all in the same 'phase') 
			def initialize(id: nil, name: nil, workspace: nil, profile: nil, batch_id: nil)
				@batch_id = batch_id
				super
			end
			
			# Simulation agents can switch roles rapidly without permanent behavioral changes
			def simulate_role(role_module)
				acting_as(role_module) do
					yield if block_given?
				end
			end

			def phase
				@phase
			end

			def participates_in_reality?
				false
			end
		end
	end
end
