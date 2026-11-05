module Subtext
	module Representations
		class GroupContext
			attr_reader :agents

			def initialize(agents)
				@agents = agents
			end

			def >>(transformation)
				@agents.map { |agent| agent >> transformation }
			end

			def <<(context_layer)
				@agents.each { |agent| agent << context_layer }
				self
			end

			def each(&block) = @agents.each(&block)
			def map(&block)  = @agents.map(&block)

			def select(&block)
				GroupContext.new(@agents.select(&block))
			end

			def size = @agents.size

			def inspect
				"<Subtext::Representations::GroupContext size=#{size}>"
			end
		end
	end
end
