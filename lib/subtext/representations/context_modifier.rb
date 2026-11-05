module Subtext
	module Representations
		class ContextModifier
			attr_reader :type, :intensity, :options

			def initialize(type, intensity = :medium, **options)
				@type = type
				@intensity = intensity
				@options = options
			end

			def call(target)
				target.apply_context_modifier(self)
			end

			def intensity_value
				case @intensity
				when Numeric then @intensity
				when :low    then 0.5
				when :medium then 1.0
				when :high   then 1.5
				when :extreme then 2.0
				else 1.0
				end
			end

			# Compose modifiers with +
			def +(other)
				CompositeModifier.new([self, other], :merge)
			end

			# Alternative composition with |
			def |(other)
				CompositeModifier.new([self, other], :override)
			end

			# Scale intensity
			def scale(factor)
				new_intensity = case @intensity
				when Numeric then @intensity * factor
				when :low    then factor > 1 ? :medium : :low
				when :medium then factor > 1 ? :high : :low
				when :high   then factor > 1 ? :extreme : :medium
				else @intensity
				end
				ContextModifier.new(@type, new_intensity, **@options)
			end

			def to_h
				{ type: @type, intensity: @intensity, **@options }
			end

			def inspect
				"<Subtext::Representations::ContextModifier type=#{@type} intensity=#{@intensity}>"
			end
		end

		class CompositeModifier < ContextModifier
			attr_reader :modifiers, :strategy

			def initialize(modifiers, strategy = :merge)
				@modifiers = modifiers
				@strategy = strategy
			end

			def call(target)
				case @strategy
				when :merge    then @modifiers.each { |mod| mod.call(target) }
				when :override then @modifiers.last.call(target)
				end
				target
			end

			def to_h
				{ composite: @modifiers.map(&:to_h), strategy: @strategy }
			end
		end
	end
end
