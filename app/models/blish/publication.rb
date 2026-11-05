module Blish
	class Publication < ActiveRecord::Base
		self.table_name = "blish_publications"

		belongs_to :publishable, polymorphic: true

		validates :source_identifier, presence: true
		validates :namespace, presence: true

		def page_title
			metadata&.dig('page_title') || metadata&.dig(:page_title) || '—'
		end

		def book_slug
			metadata&.dig('book_slug') || metadata&.dig(:book_slug) || namespace
		end

		def external_url
			metadata&.dig('external_url') || metadata&.dig(:external_url)
		end
	end
end
