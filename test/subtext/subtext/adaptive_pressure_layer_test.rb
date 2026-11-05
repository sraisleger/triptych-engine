require_relative "../test_helper"

class AdaptivePressureLayerTest < Minitest::Test
  def setup
    @appended_events = []
    @original_append = Subtext::Events::EventStore.method(:append)
    Subtext::Events::EventStore.define_singleton_method(:append) do |aggregate, event_type:, payload: {}, clock_source: nil|
      @_adaptive_pressure_test_events ||= []
      @_adaptive_pressure_test_events << {
        aggregate: aggregate,
        event_type: event_type,
        payload: payload,
        clock_source: clock_source
      }
    end
  end

  def teardown
    recorded = Subtext::Events::EventStore.instance_variable_get(:@_adaptive_pressure_test_events) || []
    @appended_events.concat(recorded)
    Subtext::Events::EventStore.remove_instance_variable(:@_adaptive_pressure_test_events) if Subtext::Events::EventStore.instance_variable_defined?(:@_adaptive_pressure_test_events)

    Subtext::Events::EventStore.define_singleton_method(:append, @original_append)
  end

  def test_increasing_trend_applies_efficiency_mode_and_emits_event_once_per_transition
    layer = Subtext::Layers::AdaptivePressureLayer.new(agent_id: "agent_01", region: "workspace.lab")

    state_1 = layer.call(resource_pressure: 0.1, creativity_modifier: 1.0, exploration_modifier: 1.0)
    state_2 = layer.call(resource_pressure: 0.2, creativity_modifier: 1.0, exploration_modifier: 1.0)
    state_3 = layer.call(resource_pressure: 0.3, creativity_modifier: 1.0, exploration_modifier: 1.0)
    state_4 = layer.call(resource_pressure: 0.4, creativity_modifier: 1.0, exploration_modifier: 1.0)

    assert_equal :stable, state_1[:pressure_trend]
    assert_equal :stable, state_2[:pressure_trend]
    assert_equal :increasing, state_3[:pressure_trend]
    assert_equal true, state_3[:efficiency_mode]
    assert_in_delta 0.7, state_3[:creativity_modifier], 0.0001
    assert_in_delta 0.8, state_3[:exploration_modifier], 0.0001
    assert_equal :increasing, state_4[:pressure_trend]

    events = Subtext::Events::EventStore.instance_variable_get(:@_adaptive_pressure_test_events) || []
    trend_events = events.select { |evt| evt[:event_type].to_s == "pressure_trend_updated" }
    increasing_events = trend_events.select { |evt| evt[:payload][:trend_vector] == :increasing }
    assert_equal 1, increasing_events.size
    assert_equal "agent_01", increasing_events.first[:aggregate]
    assert_equal :increasing, increasing_events.first[:payload][:trend_vector]
  end

  def test_decreasing_trend_applies_expansion_mode
    layer = Subtext::Layers::AdaptivePressureLayer.new(agent_id: "agent_02", region: "workspace.lab")

    layer.call(resource_pressure: 0.5, creativity_modifier: 1.0, exploration_modifier: 1.0)
    layer.call(resource_pressure: 0.4, creativity_modifier: 1.0, exploration_modifier: 1.0)
    state = layer.call(resource_pressure: 0.3, creativity_modifier: 1.0, exploration_modifier: 1.0)

    assert_equal :decreasing, state[:pressure_trend]
    assert_equal true, state[:expansion_mode]
    assert_in_delta 1.3, state[:creativity_modifier], 0.0001
    assert_in_delta 1.2, state[:exploration_modifier], 0.0001
  end
end
