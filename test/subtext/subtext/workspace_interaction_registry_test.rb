require_relative "../test_helper"

class WorkspaceInteractionRegistryTest < Minitest::Test
	def test_register_interaction_accepts_interaction_id_only_contract
		workspace = Subtext::Workspace.new("ws-reg")
		interaction = Struct.new(:interaction_id).new("ix-legacy")

		workspace.register_interaction(interaction)

		assert_includes workspace.active_interactions, interaction
	end

	def test_active_interactions_includes_items_without_active_predicate
		workspace = Subtext::Workspace.new("ws-active")
		passive = Object.new

		workspace.register_interaction(passive)

		assert_includes workspace.active_interactions, passive
	end
end
