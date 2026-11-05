require_relative "../test_helper"

class RoutingTest < Minitest::Test
	def setup
		LocalBus.reset!
		Rez.reset!
		Rez.registry.register("subtext", Subtext::Routing::LocationHandler)
		clear_stack_registry
	end

	def teardown
		Rez.reset!
		Rez.registry.register("subtext", Subtext::Routing::LocationHandler)
		clear_stack_registry
	end

	def clear_stack_registry
		if Subtext::Routing::StackRegistry.instance_variable_defined?(:@instance)
			Subtext::Routing::StackRegistry.remove_instance_variable(:@instance)
		end
	end

	def make_stack(name = "test")
		Subtext::Layers::BehaviorStack.new(name)
	end
end

# --- StackRegistry ---

class StackRegistryTest < Minitest::Test
	def setup
		clear_stack_registry
	end

	def teardown
		clear_stack_registry
	end

	def test_register_and_resolve_exact_path
		stack = Object.new
		Subtext::Routing::StackRegistry.register("workspace.lab", stack)

		assert_equal stack, Subtext::Routing::StackRegistry.resolve("workspace.lab")
	end

	def test_registered_returns_false_for_unregistered
		refute Subtext::Routing::StackRegistry.registered?("nonexistent.path")
	end

	def test_all_paths_returns_registered_keys
		Subtext::Routing::StackRegistry.register("a.b", Object.new)
		Subtext::Routing::StackRegistry.register("c.d", Object.new)

		paths = Subtext::Routing::StackRegistry.all_paths
		assert_includes paths, "a.b"
		assert_includes paths, "c.d"
	end

	def test_resolve_closest_finds_exact_match
		stack = Object.new
		Subtext::Routing::StackRegistry.register("workspace.lab", stack)

		assert_equal stack, Subtext::Routing::StackRegistry.resolve_closest("workspace.lab")
	end

	def test_resolve_closest_falls_back_to_parent
		stack = Object.new
		Subtext::Routing::StackRegistry.register("workspace.lab", stack)

		assert_equal stack, Subtext::Routing::StackRegistry.resolve_closest("workspace.lab.zones.quiet")
	end

	def test_resolve_closest_falls_back_progressively
		parent_stack = Object.new
		deep_stack = Object.new
		Subtext::Routing::StackRegistry.register("workspace", parent_stack)
		Subtext::Routing::StackRegistry.register("workspace.lab.zones", deep_stack)

		assert_equal deep_stack, Subtext::Routing::StackRegistry.resolve_closest("workspace.lab.zones.quiet")
		assert_equal parent_stack, Subtext::Routing::StackRegistry.resolve_closest("workspace.other.places")
	end

	def test_resolve_closest_returns_nil_for_no_match
		assert_nil Subtext::Routing::StackRegistry.resolve_closest("completely.unknown.path")
	end

	def clear_stack_registry
		if Subtext::Routing::StackRegistry.instance_variable_defined?(:@instance)
			Subtext::Routing::StackRegistry.remove_instance_variable(:@instance)
		end
	end
end

# --- BehavioralRouter ---

class BehavioralRouterTest < Minitest::Test
	def setup
		LocalBus.reset!
		Rez.reset!
		Rez.registry.register("subtext", Subtext::Routing::LocationHandler)
		clear_stack_registry
	end

	def teardown
		Rez.reset!
		Rez.registry.register("subtext", Subtext::Routing::LocationHandler)
		clear_stack_registry
	end

	def test_register_and_route_exact_path
		router = Subtext::Routing::BehavioralRouter.new
		stack = make_stack("quiet")
		router.register("workspace.lab.zones.quiet", stack)

		result = router.route("workspace.lab.zones.quiet")
		assert result.success?
		assert_equal stack, result.value!
	end

	def test_route_returns_failure_for_unregistered_path
		router = Subtext::Routing::BehavioralRouter.new

		result = router.route("nonexistent.path")
		refute result.success?
	end

	def test_route_accepts_subtext_uri
		router = Subtext::Routing::BehavioralRouter.new
		stack = make_stack("lab")
		router.register("workspace.lab", stack)

		result = router.route("subtext:workspace/lab")
		assert result.success?
		assert_equal stack, result.value!
	end

	def test_route_falls_back_to_closest_prefix
		router = Subtext::Routing::BehavioralRouter.new
		stack = make_stack("workspace")
		router.register("workspace", stack)

		result = router.route("workspace.lab.zones.quiet")
		assert result.success?
		assert_equal stack, result.value!
	end

	def test_pattern_matches_parameterized_path
		router = Subtext::Routing::BehavioralRouter.new
		router.pattern("workspace.:region.zones.:zone") do |params|
			make_stack("dynamic-#{params[:region]}-#{params[:zone]}")
		end

		result = router.route("workspace.lab.zones.quiet")
		assert result.success?
		assert_equal "dynamic-lab-quiet", result.value!.name
	end

	def test_pattern_passes_context_to_handler
		router = Subtext::Routing::BehavioralRouter.new
		router.pattern("workspace.:region") do |params|
			"region=#{params[:region]} agent=#{params[:agent]&.object_id}"
		end

		agent = Object.new
		result = router.route("workspace.lab", agent: agent)
		assert result.success?
		assert_match(/region=lab agent=#{agent.object_id}/, result.value!)
	end

	def test_pattern_does_not_interfere_with_exact_match
		router = Subtext::Routing::BehavioralRouter.new
		exact_stack = make_stack("exact")
		router.register("workspace.lab", exact_stack)
		router.pattern("workspace.:region") { |params| make_stack("pattern") }

		result = router.route("workspace.lab")
		assert result.success?
		assert_equal exact_stack, result.value!
	end

	def test_route_returns_failure_when_no_pattern_matches
		router = Subtext::Routing::BehavioralRouter.new
		router.pattern("workspace.:region") { |params| make_stack("pattern") }

		result = router.route("other.path")
		refute result.success?
	end

	def make_stack(label)
		Subtext::Layers::BehaviorStack.new(label)
	end

	def clear_stack_registry
		if Subtext::Routing::StackRegistry.instance_variable_defined?(:@instance)
			Subtext::Routing::StackRegistry.remove_instance_variable(:@instance)
		end
	end
end

# --- ProfileBehaviorRouter ---

class ProfileBehaviorRouterTest < Minitest::Test
	def setup
		LocalBus.reset!
		Rez.reset!
		Rez.registry.register("subtext", Subtext::Routing::LocationHandler)
		clear_stack_registry
	end

	def teardown
		Rez.reset!
		Rez.registry.register("subtext", Subtext::Routing::LocationHandler)
		clear_stack_registry
	end

	def test_route_agent_uses_expression_locale
		router = Subtext::Routing::ProfileBehaviorRouter.new
		stack = make_stack("pg13")
		router.register("pg13", stack)

		agent = make_agent("en.pg13")
		result = router.route_agent(agent)
		assert result.success?
		assert_equal stack, result.value!
	end

	def test_route_agent_strips_en_prefix
		router = Subtext::Routing::ProfileBehaviorRouter.new
		stack = make_stack("r")
		router.register("r", stack)

		agent = make_agent("en.r")
		result = router.route_agent(agent)
		assert result.success?
		assert_equal stack, result.value!
	end

	def test_route_agent_with_explicit_path_overrides_locale
		router = Subtext::Routing::ProfileBehaviorRouter.new
		pg13_stack = make_stack("pg13")
		r_stack = make_stack("r")
		router.register("pg13", pg13_stack)
		router.register("r", r_stack)

		agent = make_agent("en.pg13")
		result = router.route_agent(agent, path: "r")
		assert result.success?
		assert_equal r_stack, result.value!
	end

	def test_route_accepts_agent_object_positionally
		router = Subtext::Routing::ProfileBehaviorRouter.new
		stack = make_stack("pg13")
		router.register("pg13", stack)

		agent = make_agent("en.pg13")
		result = router.route(agent)
		assert result.success?
		assert_equal stack, result.value!
	end

	def test_route_accepts_string_positionally
		router = Subtext::Routing::ProfileBehaviorRouter.new
		stack = make_stack("lab")
		router.register("workspace.lab", stack)

		result = router.route("workspace.lab")
		assert result.success?
		assert_equal stack, result.value!
	end

	def clear_stack_registry
		if Subtext::Routing::StackRegistry.instance_variable_defined?(:@instance)
			Subtext::Routing::StackRegistry.remove_instance_variable(:@instance)
		end
	end

	def make_stack(label = "test")
		Subtext::Layers::BehaviorStack.new(label)
	end

	def make_agent(locale)
		agent = Object.new
		agent.define_singleton_method(:expression_locale) { locale }
		agent
	end
end

# --- LocationHandler ---

class LocationHandlerTest < Minitest::Test
	def setup
		Rez.reset!
		Rez.registry.register("subtext", Subtext::Routing::LocationHandler)
		clear_stack_registry
	end

	def teardown
		Rez.reset!
		Rez.registry.register("subtext", Subtext::Routing::LocationHandler)
		clear_stack_registry
	end

	def test_resolves_subtext_uri_to_registered_stack
		stack = Subtext::Layers::BehaviorStack.new("test")
		Subtext::Routing::StackRegistry.register("workspace.lab", stack)

		result = Rez.resolve("subtext:workspace/lab")
		assert result.success?
		assert_equal stack, result.value!
	end

	def test_returns_failure_for_unregistered_path
		result = Rez.resolve("subtext:nonexistent/path")
		refute result.success?
	end

	def test_resolves_with_closest_prefix_fallback
		stack = Subtext::Layers::BehaviorStack.new("parent")
		Subtext::Routing::StackRegistry.register("workspace", stack)

		result = Rez.resolve("subtext:workspace/deep/nested/path")
		assert result.success?
		assert_equal stack, result.value!
	end

	def clear_stack_registry
		if Subtext::Routing::StackRegistry.instance_variable_defined?(:@instance)
			Subtext::Routing::StackRegistry.remove_instance_variable(:@instance)
		end
	end
end
