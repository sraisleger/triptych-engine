require_relative "../test_helper"

class RelationshipIndexTest < Minitest::Test
	def test_add_and_for_agent
		idx = Subtext::State::RelationshipIndex.new
		idx.add("agent1", "agent2", type: :peer, weight: 0.8)

		rels = idx.for_agent("agent1")
		assert rels.key?("agent2")
		assert_equal :peer, rels["agent2"][:type]
		assert_in_delta 0.8, rels["agent2"][:weight]
	end

	def test_add_stores_metadata
		idx = Subtext::State::RelationshipIndex.new
		idx.add("a1", "a2", metadata: { context: "lab" })

		assert_equal "lab", idx.for_agent("a1")["a2"][:metadata][:context]
	end

	def test_for_agent_returns_empty_for_unknown
		idx = Subtext::State::RelationshipIndex.new

		assert idx.for_agent("unknown").empty?
	end

	def test_peers_of_returns_only_peer_type
		idx = Subtext::State::RelationshipIndex.new
		idx.add("a1", "a2", type: :peer)
		idx.add("a1", "a3", type: :supervisor)
		idx.add("a1", "a4", type: :peer)

		peers = idx.peers_of("a1")
		assert_equal 2, peers.size
		assert_includes peers, "a2"
		assert_includes peers, "a4"
	end

	def test_peers_of_returns_empty_when_no_peers
		idx = Subtext::State::RelationshipIndex.new
		idx.add("a1", "a2", type: :supervisor)

		assert idx.peers_of("a1").empty?
	end

	def test_relationship_returns_specific_entry
		idx = Subtext::State::RelationshipIndex.new
		idx.add("a1", "a2", type: :peer, weight: 0.5)

		rel = idx.relationship("a1", "a2")
		assert_equal :peer, rel[:type]
		assert_in_delta 0.5, rel[:weight]
	end

	def test_relationship_returns_nil_for_nonexistent
		idx = Subtext::State::RelationshipIndex.new

		assert_nil idx.relationship("a1", "a2")
	end

	def test_agent_density_counts_by_locale_prefix
		idx = Subtext::State::RelationshipIndex.new

		agent1 = Object.new; agent1.define_singleton_method(:expression_locale) { "workspace.lab" }
		agent2 = Object.new; agent2.define_singleton_method(:expression_locale) { "workspace.lab" }
		agent3 = Object.new; agent3.define_singleton_method(:expression_locale) { "workspace.office" }

		assert_equal 2, idx.agent_density("workspace.lab", [agent1, agent2, agent3])
		assert_equal 1, idx.agent_density("workspace.office", [agent1, agent2, agent3])
		assert_equal 0, idx.agent_density("workspace.garage", [agent1, agent2, agent3])
	end

	def test_size_counts_unique_from_agents
		idx = Subtext::State::RelationshipIndex.new
		idx.add("a1", "a2")
		idx.add("a1", "a3")
		idx.add("a2", "a3")

		assert_equal 2, idx.size
	end

	def test_add_overwrites_existing_relationship
		idx = Subtext::State::RelationshipIndex.new
		idx.add("a1", "a2", type: :peer, weight: 0.5)
		idx.add("a1", "a2", type: :supervisor, weight: 0.9)

		rel = idx.relationship("a1", "a2")
		assert_equal :supervisor, rel[:type]
		assert_in_delta 0.9, rel[:weight]
	end
end
