require_relative "../test_helper"

class SubtextBootTest < Minitest::Test
	def setup
		LocalBus.reset!
		# Clear TickHandler subscribed flag
		Subtext::Engines::TickHandler.remove_instance_variable(:@subscribed) if Subtext::Engines::TickHandler.instance_variable_defined?(:@subscribed)
		# Clear GuiseVentAdapter installed flag
		Subtext::Adapters::GuiseVentAdapter.remove_instance_variable(:@installed) if Subtext::Adapters::GuiseVentAdapter.instance_variable_defined?(:@installed)
		# Set up Vent event_bus mock
		Vent.event_bus = MockEventBus.new
		# Reset ClockRegistry instance
		Subtext::Clocks::ClockRegistry.instance_variable_set(:@instance, nil) if Subtext::Clocks::ClockRegistry.instance_variable_defined?(:@instance)
	end

	def teardown
		LocalBus.reset!
	end

	class MockEventBus
		attr_reader :subscriptions

		def initialize
			@subscriptions = Hash.new { |h, k| h[k] = [] }
		end

		def subscribe(event_name, &block)
			@subscriptions[event_name] << block
		end
	end

	def test_boot_returns_subtext_module
		result = Subtext.boot!

		assert_equal Subtext, result
	end

	def test_boot_subscribes_tick_handler
		refute Subtext::Engines::TickHandler.instance_variable_defined?(:@subscribed)

		Subtext.boot!

		assert Subtext::Engines::TickHandler.instance_variable_get(:@subscribed)
	end

	def test_boot_installs_guise_vent_adapter
		refute Subtext::Adapters::GuiseVentAdapter.instance_variable_defined?(:@installed)

		Subtext.boot!

		assert Subtext::Adapters::GuiseVentAdapter.instance_variable_get(:@installed)
	end

	def test_boot_registers_default_clock
		Subtext.boot!

		assert Subtext::Clocks::ClockRegistry.registered?(:system)
	end

	def test_boot_is_idempotent
		Subtext.boot!
		subscribed1 = Subtext::Engines::TickHandler.instance_variable_get(:@subscribed)

		Subtext.boot!
		subscribed2 = Subtext::Engines::TickHandler.instance_variable_get(:@subscribed)

		# Should not error on second call
		assert subscribed1
		assert subscribed2
	end

	def test_boot_tick_handler_responds_to_tick
		Subtext.boot!

		# Publish a tick and verify TickHandler processes it without error
		msg = LocalBus::Message.new("subtext.tick", { clock_source: "test", at: Time.now })
		LocalBus.publish(msg)

		# No assertion needed — if no exception, the handler worked
	end

	def test_boot_guise_vent_adapter_subscribes_events
		bus = MockEventBus.new
		Vent.event_bus = bus

		Subtext.boot!

		# GuiseVentAdapter should have subscribed to at least some GUISE_EVENTS
		assert bus.subscriptions.size > 0
	end

	def test_version_returns_version_constant
		assert Subtext.version.is_a?(String)
	end

	def test_configure_yields_self
		called = false
		Subtext.configure do |d|
			called = true
			assert_equal Subtext, d
		end

		assert called
	end

	def test_context_modifier_factory_methods
		dp = Subtext.deadline_pressure(:high)
		assert dp.is_a?(Subtext::Representations::ContextModifier)
		assert_equal :deadline_pressure, dp.type

		es = Subtext.emotional_state(:happy, :high)
		assert es.is_a?(Subtext::Representations::ContextModifier)
		assert_equal :emotional_state, es.type

		fm = Subtext.focus_mode(:deep)
		assert fm.is_a?(Subtext::Representations::ContextModifier)
		assert_equal :focus, fm.type

		cs = Subtext.collaboration_style(:peer)
		assert cs.is_a?(Subtext::Representations::ContextModifier)
		assert_equal :collaboration, cs.type
	end
end
