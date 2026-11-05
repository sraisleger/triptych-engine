# Blish Manifest Parser
# Parses markdown manifests into a normalized tree structure for importing

module Blish
	class ManifestParser
		Node = Struct.new(:name, :files, :children, :metadata, :level, keyword_init: true) do
			def initialize(name:, files: [], children: [], metadata: {}, level: 0)
				super
			end
		end

		attr_reader :content, :front_matter, :tree, :mermaid_graph

		def initialize(content)
			@content = content
			@tree = nil
			@mermaid_graph = nil
		end

		def parse
			raise "FrontMatterParser gem required for manifest parsing" unless defined?(FrontMatterParser)
			parsed = FrontMatterParser::Parser.new(:md).call(content)
			@front_matter = parsed.front_matter.symbolize_keys
			body = parsed.content

			structure_type = @front_matter[:structure] || "markdown"

			@tree = case structure_type.to_s
			when "markdown"
								parse_markdown_structure(body)
			when "yaml"
								parse_yaml_structure(body)
			when "json"
								parse_json_structure(body)
			else
								raise ValidationError, "Unknown structure type: #{structure_type}"
			end

			@mermaid_graph = extract_mermaid(body)

			self
		end

		private

		def parse_markdown_structure(body)
			root = Node.new(name: "root", level: 0)
			stack = [ root ]

			body.each_line do |line|
				line = line.chomp

				# Skip mermaid blocks (simple check)
				next if line.match?(/^```mermaid/) || line.match?(/^```$/)

				if line.match?(/^#+\s+(.+)/)
					level = line[/^#+/].length
					name = line.sub(/^#+\s+/, "").strip

					node = Node.new(name: name, level: level)

					# Pop stack until we find the parent (level < current level)
					while stack.last.level >= level
						stack.pop
					end

					stack.last.children << node
					stack.push(node)
				elsif line.match?(/^\s*-\s+(.+)/)
					file = line.sub(/^\s*-\s+/, "").strip
					# Only add files to the current context if it's not the root "root" container
					# unless we want files at the very top level to be in the first H1?
					# The spec says "The first H1 defines the root directory".
					# So files before the first H1 are technically outside?
					# Let's assume files belong to the current node in the stack.
					stack.last.files << file
				end
			end

			# If the root has only one child and it's the main H1, maybe we should return that?
			# But for consistency, let's return the root container which holds the tree.
			# Actually, the spec says "The first H1 defines the root directory".
			# So if there is an H1, that is the root.

			if root.children.any? && root.children.first.level == 1
				root.children.first
			else
				root # Fallback if no H1 found, or multiple roots?
			end
		end

		def parse_yaml_structure(body)
			# Extract YAML block
			yaml_block = body[/```yaml\n(.*?)\n```/m, 1]
			raise ValidationError, "No fenced YAML block found" unless yaml_block

			data = YAML.safe_load(yaml_block)
			normalize_data_to_tree(data)
		end

		def parse_json_structure(body)
			# Extract JSON block
			json_block = body[/```json\n(.*?)\n```/m, 1]
			raise ValidationError, "No fenced JSON block found" unless json_block

			data = JSON.parse(json_block)
			normalize_data_to_tree(data)
		end

		def normalize_data_to_tree(data, name = "root", level = 1)
			# Expecting data to be a hash where keys are folder names
			# or a structure like { "Root": { "files": [], "dirs": {} } }

			# If data is a single key hash, that's the root
			if level == 1 && data.is_a?(Hash) && data.keys.size == 1
				name = data.keys.first
				content = data[name]
				return build_node(name, content, level)
			end

			# If we are passed the content directly
			build_node(name, data, level)
		end

		def build_node(name, content, level)
			node = Node.new(name: name, level: level)

			if content.is_a?(Hash)
				if content["files"]
					node.files = content["files"]
				end

				if content["dirs"]
					content["dirs"].each do |dir_name, dir_content|
						node.children << build_node(dir_name, dir_content, level + 1)
					end
				end

				# Support direct children as keys if "dirs" is not used, but "files" is present?
				# The spec example used "dirs" explicitly. Let's stick to that for safety.
			end

			node
		end

		def extract_mermaid(body)
			body[/```mermaid\n(.*?)\n```/m, 1]
		end
	end
end
