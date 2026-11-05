# frozen_string_literal: true

require "thor"
require "writers_room"

module WritersRoom
	class CLI < Thor
		class_option :help, type: :boolean, aliases: "-h", desc: "Show help"
		class_option :version, type: :boolean, aliases: "-v", desc: "Show version"

		def self.exit_on_failure?
			true
		end

		default_task :help

		def initialize(*args)
			super
			if options[:help]
				help
				exit 0
			end
			if options[:version]
				puts "WritersRoom #{WritersRoom::VERSION}"
				exit 0
			end
		end

		desc "version", "Show WritersRoom version"
		def version
			puts "WritersRoom #{WritersRoom::VERSION}"
		end

		desc "config", "Show current configuration"
		def config
			require_relative "cli/config"
			Commands::Config.new.config
		end
	end
end
