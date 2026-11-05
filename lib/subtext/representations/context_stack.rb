module Subtext
	module Representations
		class ContextStack
			attr_reader :layers

			def initialize
				@layers = []
			end

			def push(layer)
				@layers << layer
			end

			def pop
				@layers.pop
			end

			def depth
				@layers.size
			end

			def empty?
				@layers.empty?
			end

			def merged
				result = {}
				@layers.each do |layer|
					case layer
					when Hash   then result.merge!(layer)
					when Symbol then result[layer] = true
					when ContextModifier then result[layer.type] = layer.to_h
					end
				end
				result
			end

			def clear
				@layers.clear
			end

			def inspect
				"<Subtext::Representations::ContextStack depth=#{depth}>"
			end
		end
	end
end
