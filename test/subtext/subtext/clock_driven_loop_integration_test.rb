require_relative "../test_helper"

class ClockDrivenLoopIntegrationTest < Minitest::Test
	def setup
		LocalBus.reset!
		clear_module_flag(Subtext::Engines::TickHandler, :@subscribed)

		@calls = {
			collective: [],
			route_all: [],
			events: [],
			ticks: []
		}

		@original_collective_calculate = Subtext::Engines::CollectiveEnvironment.method(:calculate!) if Subtext::Engines::CollectiveEnvironment.respond_to?(:calculate!)
		Subtext::Engines::CollectiveEnvironment.define_singleton_method(:calculate!) do |clock_source: nil|
			@_clock_integration_calls ||= []
			@_clock_integration_calls << clock_source
		end

		unless Subtext::Engines.const_defined?(:ContextualBehaviorEngine)
			Subtext::Engines.const_set(:ContextualBehaviorEngine, Module.new)
		end
		@original_route_all = if Subtext::Engines::ContextualBehaviorEngine.respond_to?(:route_all!)
			Subtext::Engines::ContextualBehaviorEngine.method(:route_all!)
		end
		Subtext::Engines::ContextualBehaviorEngine.define_singleton_method(:route_all!) do |clock_source: nil|
			@_clock_integration_calls ||= []
			@_clock_integration_calls << clock_source
		end

		@original_event_append = Subtext::Events::EventStore.method(:append)
		Subtext::Events::EventStore.define_singleton_method(:append) do |aggregate, event_type:, payload: {}, clock_source: nil|
			@_clock_integration_events ||= []
			@_clock_integration_events << {
				aggregate: aggregate,
				event_type: event_type,
				payload: payload,
				clock_source: clock_source
			}
		end
	end

	def teardown
		clear_module_flag(Subtext::Engines::TickHandler, :@subscribed)
		LocalBus.reset!

		if @original_collective_calculate
			Subtext::Engines::CollectiveEnvironment.define_singleton_method(:calculate!, @original_collective_calculate)
		else
			Subtext::Engines::CollectiveEnvironment.singleton_class.send(:remove_method, :calculate!)
		end

		if @original_route_all
			Subtext::Engines::ContextualBehaviorEngine.define_singleton_method(:route_all!, @original_route_all)
		else
			Subtext::Engines::ContextualBehaviorEngine.singleton_class.send(:remove_method, :route_all!)
		end

		Subtext::Events::EventStore.define_singleton_method(:append, @original_event_append)
		Subtext::Engines::CollectiveEnvironment.remove_instance_variable(:@_clock_integration_calls) if Subtext::Engines::CollectiveEnvironment.instance_variable_defined?(:@_clock_integration_calls)
		Subtext::Engines::ContextualBehaviorEngine.remove_instance_variable(:@_clock_integration_calls) if Subtext::Engines::ContextualBehaviorEngine.instance_variable_defined?(:@_clock_integration_calls)
		Subtext::Events::EventStore.remove_instance_variable(:@_clock_integration_events) if Subtext::Events::EventStore.instance_variable_defined?(:@_clock_integration_events)
	end

	def test_system_clock_tick_drives_tick_handler_pipeline
		tick_sub = Subtext::TickBus.subscribe { |msg| @calls[:ticks] << msg.data }
		Subtext::Engines::TickHandler.subscribe!
		clock = Subtext::Clocks::SystemClock.new(name: :system, interval: 0.01)

		clock.tick!

		collective_calls = Subtext::Engines::CollectiveEnvironment.instance_variable_get(:@_clock_integration_calls) || []
		route_calls = Subtext::Engines::ContextualBehaviorEngine.instance_variable_get(:@_clock_integration_calls) || []
		events = Subtext::Events::EventStore.instance_variable_get(:@_clock_integration_events) || []

		assert_equal [:system], collective_calls
		assert_equal [:system], route_calls
		assert_equal 1, @calls[:ticks].size
		assert_equal :system, @calls[:ticks].first[:clock_source]
		assert_equal :realtime, @calls[:ticks].first[:scale]

		tick_completed_events = events.select { |evt| evt[:event_type].to_s == "tick_completed" }
		assert_equal 1, tick_completed_events.size
		assert_equal "subtext.system", tick_completed_events.first[:aggregate]
		assert_equal :system, tick_completed_events.first[:clock_source]
		assert_equal :system, tick_completed_events.first[:payload][:clock_source]
		assert_kind_of String, tick_completed_events.first[:payload][:at]
	ensure
		LocalBus.unsubscribe(tick_sub)
	end

	def test_phase_clock_ticks_from_lifecycle_events_and_stops_cleanly
		tick_sub = Subtext::TickBus.subscribe { |msg| @calls[:ticks] << msg.data }
		Subtext::Engines::TickHandler.subscribe!
		phase_clock = Subtext::Clocks::PhaseClock.new(name: :phase)
		phase_clock.start!

		LocalBus.publish("subtext.events.interaction_phase_changed", { interaction_id: "ix_01", phase: :setup })

		collective_calls = Subtext::Engines::CollectiveEnvironment.instance_variable_get(:@_clock_integration_calls) || []
		route_calls = Subtext::Engines::ContextualBehaviorEngine.instance_variable_get(:@_clock_integration_calls) || []
		events = Subtext::Events::EventStore.instance_variable_get(:@_clock_integration_events) || []
		tick_completed_events = events.select { |evt| evt[:event_type].to_s == "tick_completed" }

		assert_equal [:phase], collective_calls
		assert_equal [:phase], route_calls
		assert_equal 1, @calls[:ticks].size
		assert_equal :phase, @calls[:ticks].first[:clock_source]
		assert_equal :interaction, @calls[:ticks].first[:scale]
		assert_equal :setup, @calls[:ticks].first[:phase]
		assert_equal "ix_01", @calls[:ticks].first[:interaction_id]
		assert_equal 1, tick_completed_events.size
		assert_equal :phase, tick_completed_events.first[:clock_source]

		phase_clock.stop!
		LocalBus.publish("subtext.events.interaction_phase_changed", { interaction_id: "ix_02", phase: :closing })

		collective_after_stop = Subtext::Engines::CollectiveEnvironment.instance_variable_get(:@_clock_integration_calls) || []
		assert_equal [:phase], collective_after_stop
		assert_equal 1, @calls[:ticks].size
	ensure
		phase_clock.stop!
		LocalBus.unsubscribe(tick_sub)
	end
end
