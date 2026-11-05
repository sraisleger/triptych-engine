# Blish Client
# Internal Ruby interface for engines, agents, and services to publish content

module Blish
	class Client
		attr_reader :source, :namespace

		def initialize(source:, namespace: nil)
			@source = source.is_a?(Source) ? source : Blish.find_source(source)
			@namespace = namespace || @source.default_namespace
		end

		# Book Operations

		def books
			Book.joins(:blish_publication)
				.where(blish_publications: { namespace: @namespace })
		end

		def find_book(id)
			books.find(id)
		rescue ActiveRecord::RecordNotFound
			raise NotFoundError, "Book not found: #{id}"
		end

		def find_book_by_slug(slug)
			books.find_by!(slug:)
		rescue ActiveRecord::RecordNotFound
			raise NotFoundError, "Book not found with slug: #{slug}"
		end

		def create_book(title:, subtitle: nil, theme: nil, book_type: nil, author: nil, metadata: {})
			authorize!(:create_book)

			theme ||= Blish.configuration.default_theme
			book_type ||= Blish.configuration.default_book_type

			ActiveRecord::Base.transaction do
				book = Book.create!(
					title:,
					subtitle:,
					author:,
					theme:,
					slug: title.parameterize
				)

				create_publication!(book, metadata: metadata.merge(book_type:))
				Blish.emit(:book_created, book, @source)
				book
			end
		end

		def find_or_create_book(slug:, title: nil, **options)
			existing = books.find_by(slug:)
			return existing if existing

			create_book(title: title || slug.titleize, **options)
		end

		def update_book(book, **attributes)
			authorize!(:update_book)
			book.update!(**attributes)
			Blish.emit(:book_updated, book, @source)
			book
		end

		def archive_book(book)
			authorize!(:delete_book)
			if Blish.configuration.enable_soft_deletes
				book.update!(published: false)
			else
				book.destroy!
			end
			Blish.emit(:book_archived, book, @source)
			book
		end

		# Leaf/Content Operations

		def leaves(book = nil)
			scope = Leaf.joins(:blish_publication)
				.where(blish_publications: { namespace: @namespace })
			scope = scope.where(book:) if book
			scope
		end

		def add_page(book, title:, body:, position: :last, tags: [], metadata: {})
			authorize!(:create_leaf)
			add_leafable(book, Page, title:, body:, position:, tags:, metadata:)
		end

		def add_section(book, title:, body: nil, position: :last, metadata: {})
			authorize!(:create_leaf)
			add_leafable(book, Section, title:, body:, position:, tags: [], metadata:)
		end

		def add_picture(book, title:, image_path:, position: :last, tags: [], metadata: {})
			authorize!(:create_leaf)

			ActiveRecord::Base.transaction do
				picture = Picture.create!
				picture.image.attach(io: File.open(image_path), filename: File.basename(image_path))

				leaf = book.press(picture, title:)
				position_leaf!(leaf, position)

				create_publication!(leaf, metadata:)
				apply_tags!(leaf, tags) if tags.any?

				Blish.emit(:leaf_created, leaf, @source)
				leaf
			end
		end

		def append_entry(book, title:, body:, tags: [], metadata: {})
			authorize!(:append_entry)

			book_type = publication_for(book)&.metadata&.dig("book_type")
			if book_type && book_type != "journal"
				raise ValidationError, "append_entry only works with journal book types"
			end

			add_leafable(book, Page, title:, body:, position: :last, tags:, metadata: metadata.merge(immutable: true))
		end

		def update_leaf(leaf, **attributes)
			authorize!(:update_leaf)

			pub = publication_for(leaf)
			if pub&.metadata&.dig("immutable")
				raise ValidationError, "Cannot update immutable content"
			end

			title = attributes.delete(:title)
			leaf.update!(title:) if title
			leaf.leafable.update!(**attributes) if attributes.any?

			Blish.emit(:leaf_updated, leaf, @source)
			leaf
		end

		def archive_leaf(leaf)
			authorize!(:delete_leaf)
			leaf.update!(status: :trashed)
			Blish.emit(:leaf_archived, leaf, @source)
			leaf
		end

		def import_pages(book, pages)
			authorize!(:create_leaf)
			pages.map { |page_attrs| add_page(book, **page_attrs.symbolize_keys) }
		end

		# Search Operations

		def search(query, book: nil, limit: 50)
			authorize!(:read)
			scope = leaves(book)
			scope.joins("JOIN leaf_search_index ON leaves.id = leaf_search_index.rowid")
				.where("leaf_search_index MATCH ?", query)
				.limit(limit)
		end

		def fts_search(query, book: nil, limit: 50)
			search(query, book:, limit:)
		end

		# Publication Tracking

		def publications_for(record)
			Blish::Publication.where(publishable: record)
		end

		def publication_for(record)
			Blish::Publication.find_by(publishable: record)
		end

		private

		def authorize!(capability)
			return if @source.can?(capability)
			raise AuthorizationError, "Source '#{@source.identifier}' lacks capability: #{capability}"
		end

		def add_leafable(book, klass, title:, position:, tags:, metadata:, **attrs)
			ActiveRecord::Base.transaction do
				leafable = klass.create!(**attrs)
				leaf = book.press(leafable, title:)
				position_leaf!(leaf, position)

				create_publication!(leaf, metadata:)
				apply_tags!(leaf, tags) if tags.any?

				Blish.emit(:leaf_created, leaf, @source)
				leaf
			end
		end

		def position_leaf!(leaf, position)
			case position
			when :first then leaf.move_to_top
			when :last then leaf.move_to_bottom
			when Hash
				ref = position[:reference]
				case position[:position] || position[:where]
				when :after then leaf.insert_at(ref.position + 1)
				when :before then leaf.insert_at(ref.position)
				end
			end
		end

		def create_publication!(publishable, metadata: {})
			return unless Blish.configuration.track_publication_history

			Blish::Publication.create!(
				source_identifier: @source.identifier,
				namespace: @namespace,
				publishable:,
				metadata:,
				published_at: Time.current
			)
		end

		def apply_tags!(leaf, tags)
			return unless leaf.respond_to?(:tag_list=)
			leaf.tag_list = tags
			leaf.save!
		end
	end
end
