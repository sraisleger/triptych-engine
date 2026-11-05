module Subtext
	module Layers
		# Updated BehaviorStack — Rack-like pipeline over BaseLayer instances.
		# Supports named stacks for registry lookup.
		class BehaviorStack
			attr_reader :name, :layers

			def initialize(name = "anonymous")
				@name   = name
				@layers = []
			end

			# Add a layer instance or class+options.
			def add_layer(layer_or_class, **options)
				layer = layer_or_class.is_a?(Class) ? layer_or_class.new(**options) : layer_or_class
				@layers << layer
				self
			end

			alias_method :use, :add_layer

			# Remove a layer by index.
			def remove_layer_at(index)
				@layers.delete_at(index)
			end

			# Remove the first layer matching the given class.
			def remove_layer(layer_class)
				idx = @layers.index { |l| l.is_a?(layer_class) }
				@layers.delete_at(idx) if idx
			end

			# Apply all layers in order. Each layer receives state and returns modified state.
			def call(state)
				@layers.reduce(state) { |s, layer| layer.call(s) }
			end

			def empty? = @layers.empty?
			def size   = @layers.size
		end
	end
end
