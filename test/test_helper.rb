$LOAD_PATH.unshift File.expand_path("../lib", __dir__)

require "writers_room"
require "minitest/autorun"
require "ostruct"
require "securerandom"
require "pathname"
require "tmpdir"

# Standalone mode: add app/ paths so service/model files can be loaded
app_base = File.expand_path("../app", __dir__)
%w[services models models/concerns jobs channels].each do |dir|
  path = File.join(app_base, dir)
  $LOAD_PATH.unshift(path) if File.directory?(path)
end

# Pull in Subtext's test stubs (Guise, Vent, LocalBus, Subtext::TestHelpers, etc.)
require_relative "subtext/test_helper"

# Minimal Rails stub for standalone mode (SceneDirector etc. reference Rails.root, Rails.logger)
unless defined?(::Rails)
  module Rails
    class << self
      def root
        Pathname.new(File.expand_path("..", __dir__))
      end
      def logger
        @logger ||= Logger.new(IO::NULL)
      end
    end
  end
  require "logger"
end

# Load app services that Zeitwerk won't autoload in standalone mode
app_services = File.expand_path("../app/services/writers_room", __dir__)
Dir.glob("*.rb", base: app_services).sort.each do |f|
  require File.join(app_services, f)
end
# Load representations and subtext service subdirs
Dir.glob("{representations,subtext,character_profile}/*.rb", base: app_services).sort.each do |f|
  require File.join(app_services, f)
end
