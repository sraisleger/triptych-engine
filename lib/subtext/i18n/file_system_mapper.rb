module Subtext
	module I18n
		# Maps filesystem paths to dot-separated i18n namespace coordinates and back.
		# Enables the Software Development Agent (SDA) topology where file paths
		# become behavioral location identifiers.
		#
		# Uses FS::Space for space conversions when available; falls back to pure
		# string manipulation so the mapper works without the fs gem loaded.
		#
		# Examples:
		#   mapper = FileSystemMapper.new("/app")
		#   mapper.path_to_namespace("app/models/user.rb")
		#   # => "project.app.models.user"
		#
		#   mapper.namespace_to_path("project.app.models.user")
		#   # => Pathname("/app/app/models/user.rb")
		class FileSystemMapper
			IGNORED_EXTENSIONS = %w[.yml .yaml .json .md .txt .lock .log .erb].freeze
			PROJECT_PREFIX     = "project".freeze

			def initialize(root_path = nil)
				@root_path = root_path ? Pathname.new(root_path) : Pathname.pwd
			end

			# Convert a filesystem path to a dot-separated i18n namespace.
			# "app/models/user.rb" => "project.app.models.user"
			def path_to_namespace(file_path)
				if fs_space_available?
					path_to_namespace_via_fs(file_path)
				else
					path_to_namespace_native(file_path)
				end
			end

			# Convert a dot-separated i18n namespace back to a filesystem path.
			# "project.app.models.user" => Pathname("app/models/user.rb")
			def namespace_to_path(namespace, extension: ".rb")
				stripped = namespace.sub(/\A#{PROJECT_PREFIX}\./, "")
				parts    = stripped.split(".")
				@root_path.join(*parts).sub_ext(extension)
			end

			# Map all Ruby files under root_path → { namespace => absolute_path }
			def map_project(glob: "**/*.rb")
				Dir.glob(@root_path.join(glob)).each_with_object({}) do |file_path, mapping|
					next if IGNORED_EXTENSIONS.include?(File.extname(file_path))
					ns = path_to_namespace(file_path)
					mapping[ns] = file_path
				end
			end

			# Register a BehaviorStack for every mapped file in the StackRegistry.
			def register_all(router: Subtext::Routing::StackRegistry)
				map_project.each_value.with_object(0) do |file_path, count|
					ns    = path_to_namespace(file_path)
					stack = Subtext::Layers::BehaviorStack.new(ns)
					router.register(ns, stack)
					count + 1
				end
				self
			end

			private

			def fs_space_available?
				defined?(FS::Space)
			end

			def path_to_namespace_via_fs(file_path)
				fs_space  = FS::Space.new(file_path)
				ns_space  = fs_space.to_ns
				segments  = ns_space.segments.map { |s| 
                  s.gsub(/([A-Z]+)([A-Z][a-z])/, '\1_\2')
					.gsub(/([a-z\d])([A-Z])/, '\1_\2').downcase
    }
				([PROJECT_PREFIX] + segments).join(".")
			rescue StandardError
				path_to_namespace_native(file_path)
			end

			def path_to_namespace_native(file_path)
				rel = relative_path(file_path)
				without_ext = rel.to_s.delete_suffix(File.extname(rel.to_s))
				segments = without_ext.split("/").map { |s| sanitize_segment(s) }
				([PROJECT_PREFIX] + segments).join(".")
			end

			def relative_path(file_path)
				Pathname.new(file_path).relative_path_from(@root_path)
			rescue ArgumentError
				Pathname.new(File.basename(file_path))
			end

			def sanitize_segment(segment)
				segment.gsub(/[^a-z0-9_]/, "_").gsub(/_+/, "_").sub(/\A_/, "").sub(/_\z/, "")
			end
		end
	end
end
