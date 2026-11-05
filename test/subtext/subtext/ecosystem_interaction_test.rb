require_relative "../test_helper"

class EcosystemInteractionTest < Minitest::Test
  class StubWorkspace
    attr_reader :registered

    def initialize
      @registered = []
    end

    def register_interaction(interaction)
      @registered << interaction
    end
  end

  def setup
    @workspace = StubWorkspace.new
    @recorded_events = []
    @original_append = Subtext::Events::EventStore.method(:append)
    Subtext::Events::EventStore.define_singleton_method(:append) do |aggregate, event_type:, payload: {}, clock_source: nil|
      @_ecosystem_events ||= []
      @_ecosystem_events << {
        aggregate: aggregate,
        event_type: event_type,
        payload: payload,
        clock_source: clock_source
      }
    end
  end

  def teardown
    recorded = Subtext::Events::EventStore.instance_variable_get(:@_ecosystem_events) || []
    @recorded_events.concat(recorded)
    Subtext::Events::EventStore.remove_instance_variable(:@_ecosystem_events) if Subtext::Events::EventStore.instance_variable_defined?(:@_ecosystem_events)

    Subtext::Events::EventStore.define_singleton_method(:append, @original_append)
  end

  def test_spawn_child_registers_child_and_emits_event
    parent = Subtext::Interactions::EcosystemInteraction.new("eco_1", @workspace, [ "a1", "a2" ])
    child = parent.spawn_child(:dream_state, [ "a1" ])

    assert_instance_of Subtext::Interactions::BaseInteraction, child
    assert_equal :dream_state, child.type
    assert_equal [ child ], parent.child_interactions
    assert_includes @workspace.registered, parent
    assert_includes @workspace.registered, child

    events = Subtext::Events::EventStore.instance_variable_get(:@_ecosystem_events) || []
    spawn_events = events.select { |evt| evt[:event_type].to_s == "ecosystem_child_spawned" }
    assert_equal 1, spawn_events.size
    assert_equal "subtext.system", spawn_events.first[:aggregate]
    assert_equal "eco_1", spawn_events.first[:payload][:parent]
    assert_equal :dream_state, spawn_events.first[:payload][:type]
  end

  def test_parent_execute_runs_full_lifecycle_loop
    parent = Subtext::Interactions::EcosystemInteraction.new("eco_loop", @workspace, [])
    parent.execute

    assert_equal :completed, parent.status

    events = Subtext::Events::EventStore.instance_variable_get(:@_ecosystem_events) || []
    completion_events = events.select { |evt| evt[:event_type].to_s == "interaction_completed" }
    assert_equal 1, completion_events.size
    assert_equal "eco_loop", completion_events.first[:payload][:interaction_id]
    assert_equal Subtext::Interactions::InteractionLifecycle::PHASES, completion_events.first[:payload][:stats].keys
  end
end
