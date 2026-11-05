# Blish Manifest Generator
# Scans a directory and generates a markdown manifest

module Blish
	class ManifestGenerator
		attr_reader :root_path

		def initialize(root_path)
			@root_path = Pathname.new(root_path)
		end

		def generate
			manifest_path = root_path.join("manifest.md")

			content = []
			content << generate_front_matter
			content << ""
			content << "# #{root_path.basename.to_s.titleize}"
			content << ""
			content << generate_structure(root_path)

			File.write(manifest_path, content.join("\n"))
			Rails.logger.info "[Blish::ManifestGenerator] Generated manifest at #{manifest_path}"
			manifest_path
		end

		private

		def generate_front_matter
			<<~YAML
				---
				title: #{root_path.basename.to_s.titleize}
				slug: #{root_path.basename.to_s.parameterize}
				type: guidebook
				structure: markdown
				---
			YAML
		end

		def generate_structure(dir, level = 0)
			lines = []

			# List files first
			files = Dir.children(dir).select { |f| File.file?(dir.join(f)) && f != "manifest.md" }.sort
			files.each do |file|
				lines << "- #{file}"
			end

			lines << "" if files.any?

			# List directories
			subdirs = Dir.children(dir).select { |f| File.directory?(dir.join(f)) }.sort
			subdirs.each do |subdir|
				next if subdir.start_with?(".") # Skip hidden dirs

				lines << ""
				lines << "#" * (level + 2) + " #{subdir.titleize}"
				lines << generate_structure(dir.join(subdir), level + 1)
			end

			lines.join("\n")
		end
	end
end
