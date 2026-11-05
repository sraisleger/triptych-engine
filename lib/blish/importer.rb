# Blish Importer
# Orchestrates the import of markdown manifests into Verse

module Blish
	class Importer
		attr_reader :manifest_path, :root_dir, :client, :source

		def initialize(manifest_path, source: :system)
			@manifest_path = Pathname.new(manifest_path)
			@root_dir = @manifest_path.dirname
			@source = source
			@client = Blish.client_for(source)
		end

		def import
			Rails.logger.info "[Blish::Importer] Starting import for #{manifest_path}"

			content = File.read(manifest_path)
			parser = Blish::ManifestParser.new(content).parse

			tree = parser.tree
			metadata = parser.front_matter

			# Determine book attributes
			book_slug = metadata[:slug] || tree.name.parameterize
			book_title = metadata[:title] || tree.name
			book_type = metadata[:type] || "book"

			# Create or find the book
			book = client.find_or_create_book(
				slug: book_slug,
				title: book_title,
				book_type: book_type,
				metadata: metadata.merge(imported_at: Time.current, manifest: manifest_path.basename.to_s)
			)

			# Process the tree
			process_node(tree, book)

			# Archive the manifest and its files
			archive_import

			Rails.logger.info "[Blish::Importer] Import completed for #{book.title}"
			book
		rescue StandardError => e
			stash_import(e)
			raise e
		end

		private

		def process_node(node, book, parent_section = nil)
			# If this node has a name and it's not the root (or it is the root but we want a section for it?)
			# The root usually maps to the Book itself.
			# Children of the root map to Sections or Pages.

			# Create a section for this node if it has children and isn't the root (level 0 or 1 depending on parser)
			# Parser returns the H1 as the root (level 1).

			current_context = parent_section

			if node.level > 1 # Sub-folders become sections
				current_context = client.add_section(book,
					title: node.name,
					position: :last, # Append to end
					metadata: { original_level: node.level }
				)
			end

			# Process files in this node
			node.files.each do |filename|
				file_path = root_dir.join(filename)

				if File.exist?(file_path)
					ext = File.extname(filename).downcase

					if [ ".png", ".jpg", ".jpeg", ".gif", ".webp" ].include?(ext)
						# Handle Image
						client.add_picture(book,
							title: filename.sub(/\.[^.]+$/, "").titleize,
							image_path: file_path,
							position: :last,
							metadata: { filename: filename }
						)
					else
						# Handle Text/Markdown/Ruby
						file_content = File.read(file_path)

						# Wrap Ruby code in markdown fence
						if ext == ".rb"
							file_content = "```ruby\n#{file_content}\n```"
						end

						# Extract title from file content (first H1) or filename
						page_title = extract_title(file_content) || filename.sub(/\.[^.]+$/, "").titleize

						client.add_page(book,
							title: page_title,
							body: file_content,
							position: :last,
							metadata: { filename: filename }
						)
					end
				else
					Rails.logger.warn "[Blish::Importer] File not found: #{file_path}"
				end
			end

			# Process children
			node.children.each do |child|
				process_node(child, book, current_context)
			end
		end

		def extract_title(content)
			content[/^#\s+(.+)$/, 1]
		end

		def archive_import
			archive_dir = root_dir.parent.parent.join("archive", Time.current.strftime("%Y-%m-%d"))
			FileUtils.mkdir_p(archive_dir)

			# Move the manifest
			FileUtils.mv(manifest_path, archive_dir)

			# Move the files referenced? Or just the whole folder if it was a folder import?
			# The listener watches `ports/import`.
			# If the manifest is `ports/import/manifest.md`, and files are in `ports/import/images/...`
			# We should probably move the related files too.
			# For now, let's assume the manifest is self-contained or we move the whole directory if it's a package.
			# If the manifest is in the root of `import`, it's tricky.
			# Ideally, each import is a subfolder in `ports/import`.

			# If the manifest is inside a subdirectory of `ports/import`, move that subdirectory.
			if root_dir.basename.to_s != "import"
				FileUtils.mv(root_dir, archive_dir)
			end
		end

		def stash_import(error)
			stash_dir = root_dir.parent.parent.join("stash", Time.current.strftime("%Y-%m-%d-%H%M%S"))
			FileUtils.mkdir_p(stash_dir)

			File.write(stash_dir.join("error.log"), error.full_message)

			if root_dir.basename.to_s != "import"
				FileUtils.mv(root_dir, stash_dir)
			else
				FileUtils.mv(manifest_path, stash_dir)
			end

			Rails.logger.error "[Blish::Importer] Import failed, stashed to #{stash_dir}"
		end
	end
end
