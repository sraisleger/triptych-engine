# Blish Publisher
# Core publishing service with utility methods for batch operations and validation

module Blish
	class Publisher
		class << self
			# Convenience method to get a client for a source
			def client_for(source_identifier)
				Blish.client_for(source_identifier)
			end

			# Batch publish multiple items
			def batch_publish(source_identifier, items)
				client = client_for(source_identifier)

				results = { success: [], failed: [] }

				items.each do |item|
					result = publish_item(client, item)
					if result[:success]
						results[:success] << result[:record]
					else
						results[:failed] << { item:, error: result[:error] }
					end
				end

				results
			end

			# Validate content before publishing
			def validate(content_type:, **attrs)
				errors = []

				case content_type.to_sym
				when :book
					errors << "Title is required" if attrs[:title].blank?
				when :page
					errors << "Title is required" if attrs[:title].blank?
					errors << "Body is required" if attrs[:body].blank?
				when :section
					errors << "Title is required" if attrs[:title].blank?
				end

				{ valid: errors.empty?, errors: }
			end

			# Generate a unique slug for a book
			def generate_slug(title, namespace: nil)
				base_slug = title.parameterize
				slug = namespace ? "#{namespace}-#{base_slug}" : base_slug

				counter = 1
				while Book.exists?(slug:)
					slug = "#{base_slug}-#{counter}"
					counter += 1
				end

				slug
			end

			private

			def publish_item(client, item)
				case item[:type]&.to_sym
				when :book
					record = client.create_book(**item.except(:type))
				when :page
					book = item[:book] || client.find_book_by_slug(item[:book_slug])
					record = client.add_page(book, **item.except(:type, :book, :book_slug))
				when :section
					book = item[:book] || client.find_book_by_slug(item[:book_slug])
					record = client.add_section(book, **item.except(:type, :book, :book_slug))
				else
					raise ValidationError, "Unknown content type: #{item[:type]}"
				end

				{ success: true, record: }
			rescue StandardError => e
				{ success: false, error: e.message }
			end
		end
	end
end
