require_relative "../test_helper"

class RepresentationBaseTest < Minitest::Test
	class TestSource
		def self.representation_registry
			{ narrative: Subtext::Representations::Narrative }
		end

		def as(type, context = {})
			Subtext::Representations::Narrative.new(self, context)
		end

		def id
			"test-source"
		end
	end

	def test_initialize_stores_source_and_context
		repr = Subtext::Representations::Base.new("source", { key: "value" })

		assert_equal "source", repr.source
		assert_equal({ key: "value" }, repr.context)
	end

	def test_apply_context_layers_merges
		repr = Subtext::Representations::Base.new("source")
		repr.apply_context_layers({ mood: :happy, urgency: :low })

		assert_equal :happy, repr.context_value(:mood)
		assert_equal :low, repr.context_value(:urgency)
	end

	def test_context_value_falls_back_to_context_then_default
		repr = Subtext::Representations::Base.new("source", { key: "from_context" })
		repr.apply_context_layers({ key: "from_layer" })

		assert_equal "from_layer", repr.context_value(:key)
		assert_equal "from_context", repr.context_value(:missing_key, "from_context")
		assert_nil repr.context_value(:nonexistent)
	end

	def test_has_context_checks_both_layers_and_context
		repr = Subtext::Representations::Base.new("source", { a: 1 })
		repr.apply_context_layers({ b: 2 })

		assert repr.has_context?(:a)
		assert repr.has_context?(:b)
		refute repr.has_context?(:c)
	end

	def test_apply_context_modifier_tracks_applied
		modifier = Subtext::Representations::ContextModifier.new(:focus, :high)
		repr = Subtext::Representations::Base.new("source")
		repr.apply_context_modifier(modifier)

		assert_equal [modifier], repr.active_modifiers
	end

	def test_as_delegates_to_source
		source = TestSource.new
		repr = Subtext::Representations::Base.new(source, { original: true })
		result = repr.as(:narrative, { extra: true })

		assert result.is_a?(Subtext::Representations::Narrative)
	end
end

class ContextModifierTest < Minitest::Test
	def test_initialize_stores_type_and_intensity
		mod = Subtext::Representations::ContextModifier.new(:focus, :high, mode: :deep)

		assert_equal :focus, mod.type
		assert_equal :high, mod.intensity
		assert_equal({ mode: :deep }, mod.options)
	end

	def test_intensity_value_maps_symbols_to_floats
		assert_in_delta 0.5, Subtext::Representations::ContextModifier.new(:x, :low).intensity_value
		assert_in_delta 1.0, Subtext::Representations::ContextModifier.new(:x, :medium).intensity_value
		assert_in_delta 1.5, Subtext::Representations::ContextModifier.new(:x, :high).intensity_value
		assert_in_delta 2.0, Subtext::Representations::ContextModifier.new(:x, :extreme).intensity_value
	end

	def test_intensity_value_passes_through_numeric
		assert_in_delta 3.14, Subtext::Representations::ContextModifier.new(:x, 3.14).intensity_value
	end

	def test_intensity_value_defaults_to_medium_for_unknown
		assert_in_delta 1.0, Subtext::Representations::ContextModifier.new(:x, :unknown).intensity_value
	end

	def test_call_applies_modifier_to_target
		mod = Subtext::Representations::ContextModifier.new(:focus, :high)
		repr = Subtext::Representations::Base.new("source")
		mod.call(repr)

		assert_equal [mod], repr.active_modifiers
	end

	def test_compose_with_plus_creates_composite_merge
		mod1 = Subtext::Representations::ContextModifier.new(:focus, :low)
		mod2 = Subtext::Representations::ContextModifier.new(:emotional_state, :high)
		composite = mod1 + mod2

		assert composite.is_a?(Subtext::Representations::CompositeModifier)
		assert_equal :merge, composite.strategy
		assert_equal 2, composite.modifiers.size
	end

	def test_compose_with_pipe_creates_composite_override
		mod1 = Subtext::Representations::ContextModifier.new(:focus, :low)
		mod2 = Subtext::Representations::ContextModifier.new(:focus, :high)
		composite = mod1 | mod2

		assert composite.is_a?(Subtext::Representations::CompositeModifier)
		assert_equal :override, composite.strategy
	end

	def test_scale_increases_intensity
		mod = Subtext::Representations::ContextModifier.new(:focus, :medium)
		scaled = mod.scale(2)

		assert_equal :high, scaled.intensity
	end

	def test_scale_decreases_intensity
		mod = Subtext::Representations::ContextModifier.new(:focus, :medium)
		scaled = mod.scale(0.5)

		assert_equal :low, scaled.intensity
	end

	def test_scale_with_numeric_intensity
		mod = Subtext::Representations::ContextModifier.new(:focus, 1.0)
		scaled = mod.scale(2.5)

		assert_in_delta 2.5, scaled.intensity
	end

	def test_to_h_includes_type_intensity_and_options
		mod = Subtext::Representations::ContextModifier.new(:focus, :high, mode: :deep)

		assert_equal({ type: :focus, intensity: :high, mode: :deep }, mod.to_h)
	end
end

class CompositeModifierTest < Minitest::Test
	def test_merge_strategy_applies_all_modifiers
		mod1 = Subtext::Representations::ContextModifier.new(:focus, :low)
		mod2 = Subtext::Representations::ContextModifier.new(:emotional_state, :high)
		composite = Subtext::Representations::CompositeModifier.new([mod1, mod2], :merge)

		repr = Subtext::Representations::Base.new("source")
		composite.call(repr)

		assert_equal 2, repr.active_modifiers.size
	end

	def test_override_strategy_applies_only_last
		mod1 = Subtext::Representations::ContextModifier.new(:focus, :low)
		mod2 = Subtext::Representations::ContextModifier.new(:focus, :high)
		composite = Subtext::Representations::CompositeModifier.new([mod1, mod2], :override)

		repr = Subtext::Representations::Base.new("source")
		composite.call(repr)

		assert_equal 1, repr.active_modifiers.size
		assert_equal mod2, repr.active_modifiers.first
	end

	def test_to_h_includes_modifiers_and_strategy
		mod1 = Subtext::Representations::ContextModifier.new(:focus, :low)
		composite = Subtext::Representations::CompositeModifier.new([mod1], :merge)

		expected = { composite: [mod1.to_h], strategy: :merge }
		assert_equal expected, composite.to_h
	end
end

class ContextStackTest < Minitest::Test
	def test_push_and_pop
		stack = Subtext::Representations::ContextStack.new
		stack.push(:suspicious)
		stack.push(:alert)

		assert_equal 2, stack.depth
		assert_equal :alert, stack.pop
		assert_equal 1, stack.depth
	end

	def test_empty_and_clear
		stack = Subtext::Representations::ContextStack.new
		assert stack.empty?

		stack.push(:test)
		refute stack.empty?

		stack.clear
		assert stack.empty?
	end

	def test_merged_with_hash_layers
		stack = Subtext::Representations::ContextStack.new
		stack.push({ mood: :happy })
		stack.push({ urgency: :low })

		assert_equal({ mood: :happy, urgency: :low }, stack.merged)
	end

	def test_merged_with_symbol_layers
		stack = Subtext::Representations::ContextStack.new
		stack.push(:suspicious)
		stack.push(:alert)

		assert_equal({ suspicious: true, alert: true }, stack.merged)
	end

	def test_merged_with_context_modifier_layers
		stack = Subtext::Representations::ContextStack.new
		mod = Subtext::Representations::ContextModifier.new(:focus, :high, mode: :deep)
		stack.push(mod)

		merged = stack.merged
		assert_equal true, merged.key?(:focus)
		assert_equal :high, merged[:focus][:intensity]
	end

	def test_merged_with_empty_stack
		stack = Subtext::Representations::ContextStack.new

		assert_equal({}, stack.merged)
	end
end

class EngineTest < Minitest::Test
	class TestSource
		def self.representation_registry
			{ narrative: Subtext::Representations::Narrative }
		end

		def id
			"engine-test"
		end
	end

	def test_as_returns_representation
		engine = Subtext::Representations::Engine.new(TestSource.new)
		repr = engine.as(:narrative)

		assert repr.is_a?(Subtext::Representations::Narrative)
	end

	def test_as_caches_results
		source = TestSource.new
		engine = Subtext::Representations::Engine.new(source)
		repr1 = engine.as(:narrative)
		repr2 = engine.as(:narrative)

		assert_same repr1, repr2
	end

	def test_as_with_different_context_does_not_cache_hit
		engine = Subtext::Representations::Engine.new(TestSource.new)
		repr1 = engine.as(:narrative, { a: 1 })
		repr2 = engine.as(:narrative, { b: 2 })

		refute_same repr1, repr2
	end

	def test_has_representation_for_registered_type
		engine = Subtext::Representations::Engine.new(TestSource.new)

		assert engine.has_representation?(:narrative)
	end

	def test_has_representation_for_dynamic_type
		engine = Subtext::Representations::Engine.new(TestSource.new)

		assert engine.has_representation?(:custom_thing)
	end

	def test_does_not_have_representation_for_internal_type
		engine = Subtext::Representations::Engine.new(TestSource.new)

		refute engine.has_representation?(:_internal)
	end

	def test_invalidate_cache_clears_cache
		engine = Subtext::Representations::Engine.new(TestSource.new)
		engine.as(:narrative)
		engine.invalidate_cache

		# After invalidation, new call should produce a new object
		repr = engine.as(:narrative)
		assert repr.is_a?(Subtext::Representations::Narrative)
	end

	def test_available_representations_includes_registered
		engine = Subtext::Representations::Engine.new(TestSource.new)
		types = engine.available_representations

		assert_includes types, :narrative
	end

	def test_as_observed_by_returns_for_observer
		source = TestSource.new
		engine = Subtext::Representations::Engine.new(source)
		observer = Object.new

		repr = engine.as_observed_by(observer)
		assert repr.is_a?(Subtext::Representations::ForObserver)
	end
end

class ForObserverTest < Minitest::Test
	class TestSource
		def id
			"obs-test"
		end

		def class
			TestSource
		end

		def rep_context_stack
			OpenStruct.new(depth: 2)
		end

		def representations
			OpenStruct.new(available_representations: [:narrative, :research])
		end

		def respond_to?(method)
			[:id, :rep_context_stack, :representations].include?(method) || super
		end
	end

	def test_visible_attributes_for_peer
		source = TestSource.new
		observer = Object.new
		repr = Subtext::Representations::ForObserver.new(source, observer, { type: :peer })

		attrs = repr.visible_attributes
		assert_equal "obs-test", attrs[:id]
		assert_equal 2, attrs[:context_depth]
		assert_equal [:narrative, :research], attrs[:representations]
	end

	def test_visible_attributes_for_supervisor_includes_internal_state
		source = TestSource.new
		observer = Object.new
		repr = Subtext::Representations::ForObserver.new(source, observer, { type: :supervisor })

		attrs = repr.visible_attributes
		assert_equal :visible, attrs[:internal_state]
	end

	def test_visible_attributes_for_stranger_only_public
		source = TestSource.new
		observer = Object.new
		repr = Subtext::Representations::ForObserver.new(source, observer, { type: :stranger })

		attrs = repr.visible_attributes
		assert_equal "obs-test", attrs[:id]
		refute attrs.key?(:context_depth)
		refute attrs.key?(:representations)
	end

	def test_available_interactions_uses_permissions
		source = TestSource.new
		observer = Object.new
		repr = Subtext::Representations::ForObserver.new(source, observer, { type: :peer, permissions: [:observe, :query, :interact] })

		assert_equal [:observe, :query, :interact], repr.available_interactions
	end

	def test_available_interactions_defaults
		source = TestSource.new
		observer = Object.new
		repr = Subtext::Representations::ForObserver.new(source, observer, { type: :peer })

		assert_equal [:observe, :query], repr.available_interactions
	end

	def test_as_role_for_observer_sidekick
		source = TestSource.new
		observer = Object.new
		repr = Subtext::Representations::ForObserver.new(source, observer, { type: :peer })

		result = repr.as_role_for_observer(:sidekick, observer)
		assert_equal :sidekick, result[:role]
		assert_equal [:assist, :follow, :support], result[:capabilities]
	end

	def test_as_role_for_observer_rival
		source = TestSource.new
		observer = Object.new
		repr = Subtext::Representations::ForObserver.new(source, observer, { type: :peer })

		result = repr.as_role_for_observer(:rival, observer)
		assert_equal [:compete, :challenge], result[:capabilities]
	end

	def test_as_role_for_observer_mentor
		source = TestSource.new
		observer = Object.new
		repr = Subtext::Representations::ForObserver.new(source, observer, { type: :peer })

		result = repr.as_role_for_observer(:mentor, observer)
		assert_equal [:guide, :teach, :advise], result[:capabilities]
	end
end

class ResearchRepresentationTest < Minitest::Test
	class TestAgent
		def id
			"research-agent"
		end
	end

	def test_analyze_returns_structured_result
		agent = TestAgent.new
		research = Subtext::Representations::Research.new(agent)

		result = research.analyze("behavior patterns")
		assert_equal :exploratory_analysis, result[:methodology]
		assert result[:insights].is_a?(Array)
		assert result[:next_questions].is_a?(Array)
		assert_equal :exploration, result[:focus]
	end

	def test_analyze_with_validation_focus
		agent = TestAgent.new
		research = Subtext::Representations::Research.new(agent, { focus: :validation })

		result = research.analyze("hypothesis")
		assert_equal :hypothesis_testing, result[:methodology]
	end

	def test_synthesize_returns_patterns_and_conclusions
		agent = TestAgent.new
		research = Subtext::Representations::Research.new(agent)

		result = research.synthesize([:a, :b, :c])
		assert_match(/3 components/, result[:synthesis])
		assert result[:patterns].is_a?(Array)
		assert result[:conclusions].is_a?(Array)
	end

	def test_evaluate_returns_score_and_recommendations
		agent = TestAgent.new
		research = Subtext::Representations::Research.new(agent)

		result = research.evaluate("quality criteria")
		assert_in_delta 0.85, result[:score]
		assert result[:recommendations].is_a?(Array)
	end

	def test_collaborate_on_returns_style_and_resources
		agent = TestAgent.new
		research = Subtext::Representations::Research.new(agent, { style: :peer })

		result = research.collaborate_on("AI safety")
		assert_equal :peer, result[:collaboration_style]
		assert_equal 1.0, result[:engagement_level]
	end

	def test_responds_to_query_types
		agent = TestAgent.new
		research = Subtext::Representations::Research.new(agent)

		assert research.responds_to?(:analysis)
		assert research.responds_to?(:synthesis)
		assert research.responds_to?(:evaluation)
		refute research.responds_to?(:unknown_type)
	end

	def test_execute_query_returns_results
		agent = TestAgent.new
		research = Subtext::Representations::Research.new(agent)

		result = research.execute_query("test query")
		assert_equal "test query", result[:query]
		assert_in_delta 0.85, result[:confidence]
	end

	def test_explain_capabilities
		agent = TestAgent.new
		research = Subtext::Representations::Research.new(agent)

		result = research.explain_capabilities
		assert_includes result[:capabilities], :analyze
		assert_equal :exploration, result[:focus]
	end

	def test_focus_modifier_changes_intensity
		agent = TestAgent.new
		research = Subtext::Representations::Research.new(agent)
		mod = Subtext::Representations::ContextModifier.new(:focus, :high, mode: :validation)
		research.apply_context_modifier(mod)

		result = research.analyze("test")
		assert_equal :validation, result[:focus]
		assert_in_delta 0.9, result[:confidence]
	end
end

class NarrativeRepresentationTest < Minitest::Test
	class TestAgent
		def id
			"narrator-agent"
		end
	end

	def test_speak_returns_dialogue
		agent = TestAgent.new
		narrative = Subtext::Representations::Narrative.new(agent)

		result = narrative.speak("Hello world")
		assert_equal :dialogue, result[:type]
		assert_equal "narrator-agent", result[:character]
		assert_equal "Hello world", result[:content]
	end

	def test_speak_with_custom_character_name
		agent = TestAgent.new
		narrative = Subtext::Representations::Narrative.new(agent, { character_name: "Hero" })

		result = narrative.speak("Hi")
		assert_equal "Hero", result[:character]
	end

	def test_listen_returns_listening_with_understanding
		agent = TestAgent.new
		narrative = Subtext::Representations::Narrative.new(agent)

		result = narrative.listen("This is a longer message with many words")
		assert_equal :listening, result[:type]
		assert_equal :full, result[:understanding]
	end

	def test_listen_short_message_partial_understanding
		agent = TestAgent.new
		narrative = Subtext::Representations::Narrative.new(agent)

		result = narrative.listen("Hi there")
		assert_equal :partial, result[:understanding]
	end

	def test_understand_returns_true_for_nonempty
		agent = TestAgent.new
		narrative = Subtext::Representations::Narrative.new(agent)

		assert narrative.understand?("concept")
		refute narrative.understand?("")
	end

	def test_act_returns_action_with_consequences
		agent = TestAgent.new
		narrative = Subtext::Representations::Narrative.new(agent)

		result = narrative.act("runs forward")
		assert_equal :action, result[:type]
		assert_match(/narrator-agent runs forward/, result[:action])
		assert result[:consequences].is_a?(Array)
	end

	def test_think_returns_internal_monologue
		agent = TestAgent.new
		narrative = Subtext::Representations::Narrative.new(agent)

		result = narrative.think("I should be careful")
		assert_equal :internal_monologue, result[:type]
		assert_equal :narrator_only, result[:visibility]
		assert_match(/thinks:/, result[:thought])
	end

	def test_emotional_state_modifier_modulates_voice
		agent = TestAgent.new
		narrative = Subtext::Representations::Narrative.new(agent)
		mod = Subtext::Representations::ContextModifier.new(:emotional_state, :high, emotion: :excited)
		narrative.apply_context_modifier(mod)

		result = narrative.speak("hello")
		assert_equal "HELLO", result[:content]
	end

	def test_deadline_pressure_adds_urgency
		agent = TestAgent.new
		narrative = Subtext::Representations::Narrative.new(agent)
		mod = Subtext::Representations::ContextModifier.new(:deadline_pressure, :high)
		narrative.apply_context_modifier(mod)

		result = narrative.speak("hurry up")
		assert_match(/!!$/, result[:content])
	end
end

class RepresentableTest < Minitest::Test
	class TestRepresentable
		include Subtext::Representable

		def self.representation_registry
			{ narrative: Subtext::Representations::Narrative }
		end

		def id
			"rep-test"
		end
	end

	def test_as_returns_representation
		obj = TestRepresentable.new
		repr = obj.as(:narrative)

		assert repr.is_a?(Subtext::Representations::Narrative)
	end

	def test_shovel_absorbs_context_modifier
		obj = TestRepresentable.new
		mod = Subtext::Representations::ContextModifier.new(:focus, :high)
		obj << mod

		assert_equal 1, obj.rep_context_stack.depth
	end

	def test_shovel_with_symbol
		obj = TestRepresentable.new
		obj << :suspicious

		assert_equal 1, obj.rep_context_stack.depth
	end

	def test_clear_rep_context
		obj = TestRepresentable.new
		obj << :test
		obj.clear_rep_context

		assert obj.rep_context_stack.empty?
	end

	def test_representations_returns_engine
		obj = TestRepresentable.new

		assert obj.representations.is_a?(Subtext::Representations::Engine)
	end

	def test_representations_caches_engine
		obj = TestRepresentable.new

		assert_same obj.representations, obj.representations
	end

	def test_invalidate_representations_clears_cache
		obj = TestRepresentable.new
		obj.as(:narrative)
		obj.invalidate_representations

		# Should not error and should produce a new representation
		repr = obj.as(:narrative)
		assert repr.is_a?(Subtext::Representations::Narrative)
	end
end
