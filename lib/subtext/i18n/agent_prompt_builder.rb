module Subtext
  module I18n
	# Composes role-specific prompts for agents from:
	#   - shared workspace context (from i18n)
	#   - domain/namespace context (from i18n)
	#   - agent's current effective state
	#   - locale template keyed by agent role
	#
	# Used in the SDA topology where developer/tdd_agent/docs_agent all receive
	# role-specific prompts for the same file location.
	class AgentPromptBuilder
	  Location = Struct.new(:i18n_path, :file_path)

	  def initialize(mapper: nil)
		@mapper = mapper || FileSystemMapper.new
	  end

	  def build(agent:, location:)
		i18n_path  = resolve_i18n_path(location)
		agent_role = resolve_role(agent)
		state      = resolve_state(agent)

		sections = [
		  shared_context(i18n_path),
		  domain_context(i18n_path),
		  location_section(location, i18n_path, state),
		  role_instructions(agent_role, i18n_path, state)
		].compact.reject(&:empty?)

		sections.join("\n\n")
	  end

	  def build_for_file(agent:, file_path:)
		i18n_path = @mapper.path_to_namespace(file_path)
		build(agent: agent, location: Location.new(i18n_path, file_path))
	  end

	  private

	  def resolve_i18n_path(location)
		return location.i18n_path if location.respond_to?(:i18n_path)
		return @mapper.path_to_namespace(location.to_s) if location.respond_to?(:to_s)
		"project"
	  end

	  def resolve_role(agent)
		agent.respond_to?(:role) ? agent.role.to_s : "default"
	  end

	  def resolve_state(agent)
		if agent.respond_to?(:effective_state) && agent.effective_state
		  agent.effective_state
		elsif agent.respond_to?(:profile_state)
		  agent.profile_state
		else
		  {}
		end
	  end

	  def shared_context(i18n_path)
		root_ns = i18n_path.split(".").first(2).join(".")
		t("#{root_ns}.context.shared", default: "")
	  end

	  def domain_context(i18n_path)
		parts = i18n_path.split(".")
		ns    = parts.first(parts.size - 1).join(".")
		t("#{ns}.shared_context", default: "")
	  end

	  def location_section(location, i18n_path, state)
		file_path = location.respond_to?(:file_path) ? location.file_path : i18n_path
		lines = []
		lines << "Location: #{file_path}"
		lines << "Namespace: #{i18n_path}"
		lines << "State: #{format_state(state)}" unless state.empty?
		lines.join("\n")
	  end

	  def role_instructions(role, i18n_path, state)
		state_key = state[:pressure_trend] || state[:interaction_type] || "default"
		t("#{i18n_path}.roles.#{role}.states.#{state_key}", default: nil) ||
		  t("#{i18n_path}.roles.#{role}.instructions", default: nil) ||
		  t("#{i18n_path}.template", default: "")
	  end

	  def t(key, default: "")
		::I18n.t(key, default: default)
	  end

	  def format_state(state)
		state.compact.map { |k, v| "#{k}=#{v}" }.join(", ")
	  end
	end
  end
end
