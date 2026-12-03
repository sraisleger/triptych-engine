require "zeitwerk"

loader = Zeitwerk::Loader.for_gem
loader.ignore("#{__dir__}/blish")
loader.ignore("#{__dir__}/blish.rb")
loader.ignore("#{__dir__}/subtext")
loader.ignore("#{__dir__}/subtext.rb")
loader.ignore("#{__dir__}/backbeat")
loader.ignore("#{__dir__}/backbeat.rb")
loader.ignore("#{__dir__}/writers_room/llm_kit")
loader.ignore("#{__dir__}/writers_room/llm_kit.rb")
loader.ignore("#{__dir__}/writers_room/directable")
loader.ignore("#{__dir__}/triptych")
loader.ignore("#{__dir__}/triptych.rb")
loader.setup

require_relative "writers_room/version"
require_relative "writers_room/cuff_rule"
require "active_support/concern"
require_relative "writers_room/llm_kit"
require_relative "writers_room/directable"
require_relative "subtext"
require_relative "blish"
require_relative "writers_room/engine" if defined?(::Rails::Engine)

module WritersRoom
	class Error < StandardError; end
end

WR = WritersRoom
