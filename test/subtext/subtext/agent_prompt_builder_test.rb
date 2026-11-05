require_relative "../test_helper"

class AgentPromptBuilderTest < Minitest::Test
	def setup
		::I18n.backend = ::I18n::Backend::Simple.new
		::I18n.locale = :en
		::I18n.default_locale = :en
	end

	def store_translations(hash)
		::I18n.backend.store_translations(:en, hash)
	end

	def test_build_with_location_object
		store_translations({
			project: {
				app: {
					context: {
						shared: "Shared workspace context",
						roles: { default: { instructions: "Do the thing" } }
					},
					shared_context: "Domain context"
				}
			}
		})

		agent = Subtext::Agent.new(id: "a1")
		location = OpenStruct.new(i18n_path: "project.app.context", file_path: "app/context.rb")

		builder = Subtext::I18n::AgentPromptBuilder.new
		result = builder.build(agent: agent, location: location)

		assert_includes result, "Shared workspace context"
		assert_includes result, "Domain context"
		assert_includes result, "Location: app/context.rb"
		assert_includes result, "Namespace: project.app.context"
		assert_includes result, "Do the thing"
	end

	def test_build_with_string_location
		store_translations({})

		agent = Subtext::Agent.new(id: "a1")
		builder = Subtext::I18n::AgentPromptBuilder.new

		result = builder.build(agent: agent, location: "some.path")
		assert_includes result, "Namespace:"
	end

	def test_build_includes_state_when_present
		store_translations({})

		agent = Subtext::Agent.new(id: "a1")
		agent.effective_state = { focus_modifier: 1.5, noise_level: 0.3 }

		location = OpenStruct.new(i18n_path: "project.app", file_path: "app.rb")
		builder = Subtext::I18n::AgentPromptBuilder.new

		result = builder.build(agent: agent, location: location)

		assert_includes result, "focus_modifier=1.5"
		assert_includes result, "noise_level=0.3"
	end

	def test_build_excludes_state_when_empty
		store_translations({})

		agent = Subtext::Agent.new(id: "a1")
		location = OpenStruct.new(i18n_path: "project.app", file_path: "app.rb")
		builder = Subtext::I18n::AgentPromptBuilder.new

		result = builder.build(agent: agent, location: location)

		refute_includes result, "State:"
	end

	def test_build_uses_agent_role
		store_translations({
			project: {
				app: {
					roles: {
						developer: { instructions: "Write code" },
						default: { instructions: "Default instructions" }
					}
				}
			}
		})

		agent = Subtext::Agent.new(id: "a1")
		agent.define_singleton_method(:role) { :developer }

		location = OpenStruct.new(i18n_path: "project.app", file_path: "app.rb")
		builder = Subtext::I18n::AgentPromptBuilder.new

		result = builder.build(agent: agent, location: location)

		assert_includes result, "Write code"
		refute_includes result, "Default instructions"
	end

	def test_build_defaults_role_when_agent_has_no_role
		store_translations({
			project: {
				app: {
					roles: {
						default: { instructions: "Default role" }
					}
				}
			}
		})

		agent = Subtext::Agent.new(id: "a1")
		location = OpenStruct.new(i18n_path: "project.app", file_path: "app.rb")
		builder = Subtext::I18n::AgentPromptBuilder.new

		result = builder.build(agent: agent, location: location)

		assert_includes result, "Default role"
	end

	def test_build_for_file_uses_mapper
		store_translations({})

		mapper = Object.new
		mapper.define_singleton_method(:path_to_namespace) { |path| "mapped.#{path}" }

		agent = Subtext::Agent.new(id: "a1")
		builder = Subtext::I18n::AgentPromptBuilder.new(mapper: mapper)

		result = builder.build_for_file(agent: agent, file_path: "lib/test.rb")

		assert_includes result, "Namespace: mapped.lib/test.rb"
		assert_includes result, "Location: lib/test.rb"
	end

	def test_build_falls_back_to_template_when_no_role_instructions
		store_translations({
			project: {
				app: { template: "Generic template" }
			}
		})

		agent = Subtext::Agent.new(id: "a1")
		location = OpenStruct.new(i18n_path: "project.app", file_path: "app.rb")
		builder = Subtext::I18n::AgentPromptBuilder.new

		result = builder.build(agent: agent, location: location)

		assert_includes result, "Generic template"
	end

	def test_build_with_state_key_for_role_instructions
		store_translations({
			project: {
				app: {
					roles: {
						default: {
							states: {
								high_pressure: "Handle high pressure state"
							}
						}
					}
				}
			}
		})

		agent = Subtext::Agent.new(id: "a1")
		agent.effective_state = { pressure_trend: "high_pressure" }
		location = OpenStruct.new(i18n_path: "project.app", file_path: "app.rb")
		builder = Subtext::I18n::AgentPromptBuilder.new

		result = builder.build(agent: agent, location: location)

		assert_includes result, "Handle high pressure state"
	end

	def test_format_state_excludes_nil_values
		store_translations({})

		agent = Subtext::Agent.new(id: "a1")
		agent.effective_state = { focus: 1.0, noise: nil, energy: 0.5 }

		location = OpenStruct.new(i18n_path: "project.app", file_path: "app.rb")
		builder = Subtext::I18n::AgentPromptBuilder.new

		result = builder.build(agent: agent, location: location)

		assert_includes result, "focus=1.0"
		assert_includes result, "energy=0.5"
		refute_includes result, "noise="
	end

	def test_build_falls_back_to_profile_state
		store_translations({})

		agent = Subtext::Agent.new(id: "a1")
		location = OpenStruct.new(i18n_path: "project.app", file_path: "app.rb")
		builder = Subtext::I18n::AgentPromptBuilder.new

		result = builder.build(agent: agent, location: location)

		assert_includes result, "Location: app.rb"
	end
end
