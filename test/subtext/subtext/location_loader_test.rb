require_relative "../test_helper"

class LocationLoaderTest < Minitest::Test
	class LoaderProbeLayer < Subtext::Layers::BaseLayer
		attr_reader :received_options

		def initialize(**opts)
			super(**opts)
			@received_options = opts
		end
	end

	def setup
		Subtext::Layers.const_set(:LoaderProbeLayer, LoaderProbeLayer) unless Subtext::Layers.const_defined?(:LoaderProbeLayer)
	end

	def test_load_registers_stacks_for_locations_with_middleware
		router = FakeRouter.new
		payload = {
			workspace: {
				laboratory: {
					middleware: ["Subtext::Layers::LoaderProbeLayer"],
					environmental_factors: { noise_level: 0.1 },
					zones: {
						quiet: {
							middleware: ["Subtext::Layers::LoaderProbeLayer"]
						}
					}
				}
			}
		}

		with_i18n_stub(payload) do
			Subtext::I18n::LocationLoader.load!(router: router, locale: :en)
		end

		assert_includes router.registered_paths, "workspace.laboratory"
		assert_includes router.registered_paths, "workspace.laboratory.zones.quiet"
		refute_includes router.registered_paths, "workspace.laboratory.middleware"
		refute_includes router.registered_paths, "workspace.laboratory.environmental_factors"

		stack = router.registered["workspace.laboratory"]
		assert_instance_of Subtext::Layers::BehaviorStack, stack
		assert_equal 1, stack.layers.size
		assert_equal 0.1, stack.layers.first.received_options[:noise_level]
	end

	def test_reload_calls_i18n_reload_before_loading
		router = FakeRouter.new
		payload = { workspace: { lab: { middleware: ["Subtext::Layers::LoaderProbeLayer"] } } }
		reloaded = false

		with_i18n_stub(payload, reload_proc: -> { reloaded = true }) do
			Subtext::I18n::LocationLoader.reload!(router: router, locale: :en)
		end

		assert_equal true, reloaded
		assert_includes router.registered_paths, "workspace.lab"
	end

	private

	class FakeRouter
		attr_reader :registered

		def initialize
			@registered = {}
		end

		def register(path, stack)
			@registered[path] = stack
		end

		def registered_paths
			@registered.keys
		end
	end

	def with_i18n_stub(payload, reload_proc: -> {})
		i18n_singleton = class << ::I18n; self; end
		orig_t = i18n_singleton.instance_method(:t)
		orig_reload = i18n_singleton.instance_method(:reload!)
		orig_locale = i18n_singleton.instance_method(:locale)

		i18n_singleton.define_method(:t) { |_key, **_opts| payload }
		i18n_singleton.define_method(:reload!) { reload_proc.call }
		i18n_singleton.define_method(:locale) { :en }

		yield
	ensure
		i18n_singleton.define_method(:t, orig_t)
		i18n_singleton.define_method(:reload!, orig_reload)
		i18n_singleton.define_method(:locale, orig_locale)
	end
end
