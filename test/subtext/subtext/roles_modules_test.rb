require_relative "../test_helper"

class RolesModulesTest < Minitest::Test
	def test_interaction_role_detects_participation
		actor = Object.new
		actor.extend(Subtext::Roles::InteractionRole)
		actor.define_singleton_method(:workspace) { OpenStruct.new(active_interactions: []) }
		assert_equal false, actor.in_interaction?

		interaction = OpenStruct.new(participants: [actor])
		actor.define_singleton_method(:workspace) { OpenStruct.new(active_interactions: [interaction]) }
		assert_equal true, actor.in_interaction?
	end

	def test_narrator_role_narrate_writes_event_and_observes
		calls = []
		event_store_singleton = class << Subtext::Events::EventStore; self; end
		original_append = event_store_singleton.instance_method(:append)
		event_store_singleton.define_method(:append) do |aggregate, event_type:, payload: {}, clock_source: nil|
			calls << { aggregate: aggregate, event_type: event_type, payload: payload, clock_source: clock_source }
		end

		actor = Object.new
		actor.extend(Subtext::Roles::NarratorRole)
		actor.define_singleton_method(:workspace) { OpenStruct.new(active_interactions: []) }
		actor.define_singleton_method(:profile) { OpenStruct.new(dimension: nil) }

		result = actor.narrate("hello")

		assert_equal "hello", result
		assert_equal 1, actor.observed_events.size
		assert_equal "narration", calls.last[:event_type]
		assert_equal :narration, calls.last[:payload][:type]
	ensure
		event_store_singleton.define_method(:append, original_append)
	end

	def test_set_scene_and_clear_observations
		actor = Object.new
		actor.extend(Subtext::Roles::NarratorRole)
		actor.define_singleton_method(:workspace) { OpenStruct.new(active_interactions: []) }
		actor.define_singleton_method(:profile) { OpenStruct.new(dimension: nil) }

		actor.set_scene("dark forest")
		assert_equal 1, actor.observed_events.size
		assert_equal :scene, actor.observed_events.first[:type]

		actor.clear_observations!
		assert_equal [], actor.observed_events
	end

	def test_behavioral_acting_as_temporarily_adds_and_removes_role_methods
		klass = Class.new do
			include Guise::Concerns::Behavioral
		end
		obj = klass.new

		assert_equal false, obj.respond_to?(:narrate)

		obj.acting_as(Subtext::Roles::NarratorRole) do
			assert_equal true, obj.respond_to?(:narrate)
		end

		assert_equal false, obj.respond_to?(:narrate)
	end
end
