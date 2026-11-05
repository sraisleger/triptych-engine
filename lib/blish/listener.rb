# Blish Listener
# Watches the ports directory for new manifests and triggers the importer

module Blish
	class Listener
		def self.scan
			new.scan
		end

		def self.listen(interval: 5)
			new.listen(interval:)
		end

		def initialize
			@ports_dir = Rails.root.join("ports")
			@import_dir = @ports_dir.join("import")
			ensure_directories
		end

		attr_reader :ports_dir, :import_dir

		def scan
			Rails.logger.info "[Blish::Listener] Scanning #{import_dir}..."

			# 1. Check for auto-manifest generation
			auto_manifest_path = ports_dir.join("auto_manifest")
			if Dir.exist?(auto_manifest_path)
				auto_manifest_dirs = Dir.children(auto_manifest_path).select { |f| File.directory?(auto_manifest_path.join(f)) }
				auto_manifest_dirs.each do |dir_name|
					dir_path = auto_manifest_path.join(dir_name)
					unless File.exist?(dir_path.join("manifest.md"))
						Blish::ManifestGenerator.new(dir_path).generate
					end
				end
			end

			# 2. Check for imports
			manifests = Dir.glob(import_dir.join("**/manifest.md"))

			if manifests.empty?
				Rails.logger.info "[Blish::Listener] No manifests found."
				return
			end

			manifests.each do |manifest_path|
				next if manifest_path.include?("/.")
				process_manifest(manifest_path)
			end
		end

		def listen(interval: 5)
			Rails.logger.info "[Blish::Listener] Watching #{import_dir} (interval: #{interval}s)..."

			loop do
				scan
				sleep interval
			end
		rescue Interrupt
			Rails.logger.info "[Blish::Listener] Stopped."
		end

		private

		def ensure_directories
			FileUtils.mkdir_p(import_dir)
			FileUtils.mkdir_p(ports_dir.join("export"))
			FileUtils.mkdir_p(ports_dir.join("stash"))
			FileUtils.mkdir_p(ports_dir.join("archive"))
		end

		def process_manifest(path)
			Blish::Importer.new(path).import
		rescue StandardError => e
			Rails.logger.error "[Blish::Listener] Error processing #{path}: #{e.message}"
		end
	end
end
