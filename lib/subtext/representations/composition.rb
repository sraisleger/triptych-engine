module Subtext
	module Representations
		# Representation Composition — combine multiple representations with +, |, &
		module Composition
			class CompositeRepresentation < Base
				attr_reader :representations

				def initialize(source, representations, strategy = :merge)
					super(source, {})
					@representations = representations
					@strategy = strategy
				end

				def method_missing(method, *args, &block)
					case @strategy
					when :merge
						# Try each representation in order
						@representations.each do |repr|
							return repr.send(method, *args, &block) if repr.respond_to?(method)
						end
						super
					when :override
						# Last representation wins
						repr = @representations.reverse.find { |r| r.respond_to?(method) }
						repr ? repr.send(method, *args, &block) : super
					when :combine
						# Combine results from all representations
						results = @representations.select { |r| r.respond_to?(method) }
							.map { |r| r.send(method, *args, &block) }
						results.size == 1 ? results.first : results
					end
				end

				def respond_to_missing?(method, include_private = false)
					@representations.any? { |r| r.respond_to?(method, include_private) } || super
				end

				def inspect
					"<Subtext::Representations::CompositeRepresentation strategy=#{@strategy} count=#{@representations.size}>"
				end
			end

			# Add composition operators to representations
			module Composable
				def +(other)
					CompositeRepresentation.new(@source, [self, other], :merge)
				end

				def |(other)
					CompositeRepresentation.new(@source, [self, other], :override)
				end

				def &(other)
					CompositeRepresentation.new(@source, [self, other], :combine)
				end
			end
		end
	end
end

# Extend Base with composition operators
Subtext::Representations::Base.include(Subtext::Representations::Composition::Composable)
