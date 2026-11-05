require_relative "../test_helper"

class BehaviorStackTest < Minitest::Test
	class MarkerLayer < Subtext::Layers::BaseLayer
		def initialize(marker:, **opts)
			super(**opts)
			@marker = marker
		end

		protected

		def transform(state)
			(state[:markers] ||= []) << @marker
			state
		end
	end

	def test_add_layer_by_class_instantiates_and_stores
		stack = Subtext::Layers::BehaviorStack.new("demo")
		stack.add_layer(MarkerLayer, marker: :a)

		assert_equal 1, stack.size
		assert_instance_of MarkerLayer, stack.layers.first
	end

	def test_call_applies_layers_in_insertion_order
		stack = Subtext::Layers::BehaviorStack.new("ordered")
		stack.add_layer(MarkerLayer, marker: :first)
		stack.add_layer(MarkerLayer, marker: :second)

		result = stack.call({ markers: [] })
		assert_equal %i[first second], result[:markers]
	end

	def test_disabled_layers_are_skipped
		enabled = MarkerLayer.new(marker: :run)
		disabled = MarkerLayer.new(marker: :skip)
		disabled.disable!

		stack = Subtext::Layers::BehaviorStack.new("skip")
		stack.add_layer(enabled)
		stack.add_layer(disabled)

		result = stack.call({ markers: [] })
		assert_equal [:run], result[:markers]
	end

	def test_empty_stack_returns_state_unchanged
		stack = Subtext::Layers::BehaviorStack.new("empty")
		state = { focus_modifier: 1.0 }

		assert_equal state, stack.call(state)
	end
end
