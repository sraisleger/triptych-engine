require_relative "../test_helper"

class InteractionContractTest < Minitest::Test
  def test_base_interaction_exposes_id_alias
    interaction = Subtext::Interactions::BaseInteraction.new("ix-1", Object.new, [])

    assert_equal "ix-1", interaction.id
    assert_equal "ix-1", interaction.interaction_id
  end

  def test_base_interaction_tracks_status_through_execution
    interaction = Subtext::Interactions::BaseInteraction.new("ix-2", Object.new, [])
    fake_lifecycle = Object.new
    fake_lifecycle.define_singleton_method(:execute) { :ok }
    lifecycle_class = Subtext::Interactions::InteractionLifecycle
    singleton = class << lifecycle_class; self; end
    original_new = singleton.instance_method(:new)

    assert interaction.initialized?
    singleton.define_method(:new) { |_interaction_id, _participants, _interaction_type| fake_lifecycle }
    result = interaction.execute

    assert_equal :ok, result
    assert interaction.completed?
  ensure
    singleton.define_method(:new, original_new) if singleton && original_new
  end
end
