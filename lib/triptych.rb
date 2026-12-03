require_relative "writers_room"

require "zeitwerk"

module Triptych
  class Error < StandardError; end
end

loader = Zeitwerk::Loader.new
loader.inflector.inflect("llm" => "LLM")
loader.push_dir("#{__dir__}/triptych", namespace: Triptych)
loader.setup

require_relative "triptych/version"
require_relative "triptych/engine" if defined?(::Rails::Engine)
