module WritersRoom
	module BlishPublishable
		extend ActiveSupport::Concern

		included do
		end

		def publish_to_blish(book_slug:, book_title:, page_title:, body:, metadata: {})
			client = Blish.client_for(:writers_room)
			book = client.find_or_create_book(
				slug: book_slug,
				title: book_title,
				book_type: :transcript
			)

			page = client.add_page(book,
				title: page_title,
				body: body,
				metadata: metadata
			)

			publication_metadata = metadata.merge(
				'page_title' => page_title,
				'book_slug' => book_slug,
				'book_title' => book_title
			)
			publication_metadata['external_url'] = page.url if page.respond_to?(:url) && page.url

			Blish::Publication.create!(
				source_identifier: "#{self.class.name}-#{id}",
				namespace: 'writers_room',
				publishable: self,
				metadata: publication_metadata,
				published_at: Time.current
			)

			update_column(:generated, true) if respond_to?(:generated) && has_attribute?(:generated)
			true
		rescue => e
			Rails.logger.error "Failed to publish to Blish: #{e.message}"
			nil
		end
	end
end
