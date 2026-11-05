require_relative "../test_helper"

class IdempotentSubscriptionTest < Minitest::Test
	def setup
		clear_module_flag(Subtext::Engines::TickHandler, :@subscribed)
		clear_module_flag(Subtext::Adapters::GuiseVentAdapter, :@installed)
	end

	def teardown
		clear_module_flag(Subtext::Engines::TickHandler, :@subscribed)
		clear_module_flag(Subtext::Adapters::GuiseVentAdapter, :@installed)
	end

	def test_tick_handler_subscribe_is_idempotent
		calls = 0
		tick_bus_singleton = class << Subtext::TickBus; self; end
		original_subscribe = tick_bus_singleton.instance_method(:subscribe)

		tick_bus_singleton.define_method(:subscribe) do |&block|
			calls += 1
			block.call(OpenStruct.new(data: {})) if block
		end

		Subtext::Engines::TickHandler.subscribe!
		Subtext::Engines::TickHandler.subscribe!

		assert_equal 1, calls
	ensure
		tick_bus_singleton.define_method(:subscribe, original_subscribe)
	end

	def test_guise_adapter_install_is_idempotent
		bus = Object.new
		subscriptions = []
		bus.define_singleton_method(:subscribe) do |event_name, &block|
			subscriptions << event_name
			block
		end

		Subtext::Adapters::GuiseVentAdapter.install!(event_bus: bus)
		Subtext::Adapters::GuiseVentAdapter.install!(event_bus: bus)

		assert_equal Subtext::Adapters::GuiseVentAdapter::GUISE_EVENTS.sort, subscriptions.sort
		assert_equal Subtext::Adapters::GuiseVentAdapter::GUISE_EVENTS.uniq.size, subscriptions.size
	end
end
