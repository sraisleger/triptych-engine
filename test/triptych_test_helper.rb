require "ostruct"
require "securerandom"
require "pathname"
require "tmpdir"
require "logger"
require "minitest/autorun"

$LOAD_PATH.unshift File.expand_path("../lib", __dir__)

# Minimal Rails stub for standalone mode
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
end

# Load Triptych engine
require "triptych/config"
require "triptych/ffmpeg_helper"

# Stub ApplicationRecord for standalone mode
unless defined?(::ApplicationRecord)
  require "active_record"

  class ApplicationRecord < ActiveRecord::Base
    self.abstract_class = true
  end
end

# Load Triptych models
app_base = File.expand_path("../app", __dir__)
%w[models models/concerns services jobs channels].each do |dir|
  path = File.join(app_base, dir)
  $LOAD_PATH.unshift(path) if File.directory?(path)
end

# Load Triptych service files
triptych_services = File.join(app_base, "services", "triptych")
Dir.glob("**/*.rb", base: triptych_services).sort.each do |f|
  require File.join(triptych_services, f)
rescue LoadError, NameError => e
  # Some services may require Rails context — skip for now
end

# Load Triptych model files
triptych_models = File.join(app_base, "models", "triptych")
Dir.glob("*.rb", base: triptych_models).sort.each do |f|
  require File.join(triptych_models, f)
rescue LoadError, NameError => e
  # Some models may require DB connection — skip for now
end

# Load lib files
triptych_lib = File.expand_path("../lib/triptych", __dir__)
Dir.glob("**/*.rb", base: triptych_lib).sort.each do |f|
  require File.join(triptych_lib, f)
rescue LoadError, NameError => e
  # Some lib files may require WR — skip
end
