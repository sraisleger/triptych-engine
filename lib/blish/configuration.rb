# Blish Configuration
# Manages sources, book types, event handlers, and global settings

module Blish
	class Configuration
		attr_accessor :default_theme, :default_book_type, :enable_soft_deletes,
			:track_publication_history, :api_rate_limit, :api_token_prefix,
			:api_version

		attr_reader :sources, :book_types, :event_handlers

		BOOK_TYPES = {
			book: { display_name: "Book", access_pattern: :read_write },
			binder: { display_name: "Binder", access_pattern: :read_write },
			transcript: { display_name: "Transcript", access_pattern: :read_write },
			journal: { display_name: "Journal", access_pattern: :append_only },
			scrapbook: { display_name: "Scrapbook", access_pattern: :read_write },
			guidebook: { display_name: "Guidebook", access_pattern: :read_write },
			cookbook: { display_name: "Cookbook", access_pattern: :read_write },
			workbook: { display_name: "Workbook", access_pattern: :read_write },
			projectbook: { display_name: "Projectbook", access_pattern: :read_write }
		}.freeze

		def initialize
			@default_theme = :blue
			@default_book_type = :book
			@enable_soft_deletes = true
			@track_publication_history = true
			@api_rate_limit = 1000
			@api_token_prefix = "blish_live_"
			@api_version = "v1"

			@sources = {}
			@book_types = BOOK_TYPES.dup
			@event_handlers = Hash.new { |h, k| h[k] = [] }
		end

		def register_source(identifier, type:, display_name: nil, capabilities: [], default_namespace: nil, requires_api_token: false)
			source = Source.new(
				identifier: identifier.to_sym,
				source_type: type.to_sym,
				display_name: display_name || identifier.to_s.titleize,
				capabilities: Array(capabilities).map(&:to_sym),
				default_namespace: default_namespace || identifier.to_s,
				requires_api_token:
			)
			@sources[identifier.to_sym] = source
			source
		end

		def register_book_type(identifier, display_name:, access_pattern: :read_write, **options)
			@book_types[identifier.to_sym] = {
				display_name:,
				access_pattern: access_pattern.to_sym,
				**options
			}
		end

		def on(event_name, &block)
			@event_handlers[event_name.to_sym] << block
		end

		def emit(event_name, *args)
			@event_handlers[event_name.to_sym].each { |handler| handler.call(*args) }
		end
	end
end
