# Blish Source
# Represents a registered content producer (engine, agent, external app)

module Blish
	class Source
		TYPES = [ :engine, :internal, :external ].freeze
		CAPABILITIES = [
			:create_book, :update_book, :delete_book,
			:create_leaf, :update_leaf, :delete_leaf,
			:append_entry, :read, :search, :admin
		].freeze

		attr_reader :identifier, :source_type, :display_name, :capabilities,
			:default_namespace, :requires_api_token

		def initialize(identifier:, source_type:, display_name:, capabilities: [], default_namespace: nil, requires_api_token: false)
			validate_type!(source_type)
			validate_capabilities!(capabilities)

			@identifier = identifier.to_sym
			@source_type = source_type.to_sym
			@display_name = display_name
			@capabilities = capabilities.map(&:to_sym)
			@default_namespace = default_namespace || identifier.to_s
			@requires_api_token = requires_api_token
		end

		def can?(capability)
			capabilities.include?(capability.to_sym) || capabilities.include?(:admin)
		end

		def engine? = source_type == :engine
		def internal? = source_type == :internal
		def external? = source_type == :external

		def to_h
			{
				identifier:,
				source_type:,
				display_name:,
				capabilities:,
				default_namespace:,
				requires_api_token:
			}
		end

		private

		def validate_type!(type)
			return if TYPES.include?(type.to_sym)
			raise ConfigurationError, "Invalid source type: #{type}. Must be one of: #{TYPES.join(', ')}"
		end

		def validate_capabilities!(caps)
			invalid = caps.map(&:to_sym) - CAPABILITIES
			return if invalid.empty?
			raise ConfigurationError, "Invalid capabilities: #{invalid.join(', ')}. Valid: #{CAPABILITIES.join(', ')}"
		end
	end
end
