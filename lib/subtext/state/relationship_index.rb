module Subtext
	module State
		# Multi-key index for agent-to-agent relationships.
		# Provides the density data that CollectiveInfluenceLayer uses.
		class RelationshipIndex
			def initialize
				@ledger = Hash.new { |h, k| h[k] = {} }
			end

			# Record a directed relationship.
			# type: :peer, :supervisor, :subordinate, :antagonist, etc.
			def add(from_id, to_id, type: :peer, weight: 1.0, metadata: {})
				@ledger[from_id.to_s][to_id.to_s] = {
					type:     type,
					weight:   weight,
					metadata: metadata,
					at:       Time.current
				}
			end

			# Remove a directed relationship.
			def remove(from_id, to_id)
				@ledger[from_id.to_s]&.delete(to_id.to_s)
			end

			# Fetch all relationships for an agent.
			def for_agent(agent_id)
				@ledger[agent_id.to_s]
			end

			# Count agents in a given region (by expression_locale prefix).
			def agent_density(region_prefix, all_agents)
				all_agents.count { |a| a.expression_locale.to_s.start_with?(region_prefix) }
			end

			# Peer agents (same region, peer-type relationship).
			def peers_of(agent_id)
				for_agent(agent_id).filter_map do |other_id, rel|
					other_id if rel[:type] == :peer
				end
			end

			def relationship(from_id, to_id)
				@ledger[from_id.to_s][to_id.to_s]
			end

			def size = @ledger.size
		end
	end
end
