# Blish - Publishing client for content engines
# Vendored from workspace/blish — see PUNCH_LIST.md §0.2

return if defined?(Blish)

require_relative "blish/source"
require_relative "blish/configuration"
require_relative "blish/client"
require_relative "blish/publisher"
require_relative "blish/importer"
require_relative "blish/manifest_generator"
require_relative "blish/manifest_parser"
require_relative "blish/listener" if defined?(Rails)

module Blish
	class Error < StandardError; end
	class ConfigurationError < Error; end
	class NotFoundError < Error; end
	class AuthorizationError < Error; end
	class ValidationError < Error; end

	@configuration = Configuration.new

	class << self
		attr_reader :configuration

		def configure
			yield @configuration
		end

		def client_for(source_identifier)
			Client.new(source: source_identifier)
		end

		def find_source(identifier)
			source = @configuration.sources[identifier.to_sym]
			raise ConfigurationError, "Source not registered: #{identifier}" unless source
			source
		end

		def emit(event_name, *args)
			@configuration.emit(event_name, *args)
		end

		def register_source(identifier, **opts)
			@configuration.register_source(identifier, **opts)
		end
	end
end
