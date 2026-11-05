module Subtext
	module Representations
		class SystemResource < Base
			def initialize(source_agent, workspace_context = {})
				super
			end

			def resource_requirements
				profile = @source.respond_to?(:profile) ? @source.profile : nil
				return {} unless profile

				env_dim = profile.respond_to?(:dimension) ? profile.dimension(:environmental) : nil
				{
					cpu_cycles: env_dim&.respond_to?(:cpu_usage) ? env_dim.cpu_usage : nil,
					memory: env_dim&.respond_to?(:memory_footprint) ? env_dim.memory_footprint : nil
				}.compact
			end

			def system_interfaces
				profile = @source.respond_to?(:profile) ? @source.profile : nil
				return [] unless profile

				roles_dim = profile.respond_to?(:dimension) ? profile.dimension(:roles) : nil
				return [] unless roles_dim&.respond_to?(:available_actions)

				roles_dim.available_actions.map do |action|
					{
						endpoint: "/agents/#{@source.id}/#{action}",
						method: determine_http_method(action),
						parameters: extract_parameters(action),
						return_type: infer_return_type(action)
					}
				end
			end

			private

			def determine_http_method(action)
				case action.to_s
				when /^(get|show|list|index|find)/ then :GET
				when /^(create|add|new)/           then :POST
				when /^(update|edit|modify)/        then :PUT
				when /^(delete|remove|destroy)/     then :DELETE
				else :POST
				end
			end

			def extract_parameters(action) = []
			def infer_return_type(action)  = :json
		end
	end
end
