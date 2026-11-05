module WritersRoom
	module Engines
		module Dramatica
			module Core
				class Quad
					attr_accessor :id, :level, :elements, :parent, :children, :name

					LEVELS = [:domain, :type, :variation, :element].freeze
					QUAD_SIZE = 4

					def initialize(id:, level:, name:, elements: [], parent: nil, children: [])
						@id = id
						@level = level
						@name = name
						@elements = elements
						@parent = parent
						@children = children

						validate_quad_size! if elements.any?
					end

					def add_element(element, position: nil)
						if position
							@elements[position - 1] = element
						else
							@elements << element
						end
						validate_quad_size!
					end

					def add_child(child_quad)
						@children << child_quad
						child_quad.parent = self
					end

					def potential
						elements[0]
					end

					def resistance
						elements[1]
					end

					def current
						elements[2]
					end

					def outcome
						elements[3]
					end

					def prco
						{
							potential: potential,
							resistance: resistance,
							current: current,
							outcome: outcome
						}
					end

					def sequence
						elements.sort_by(&:temporal_order)
					end

					def flip!(axis = :horizontal)
						case axis
						when :horizontal
							@elements[0], @elements[1] = @elements[1], @elements[0]
							@elements[2], @elements[3] = @elements[3], @elements[2]
						when :vertical
							@elements[0], @elements[2] = @elements[2], @elements[0]
							@elements[1], @elements[3] = @elements[3], @elements[1]
						when :diagonal
							@elements[0], @elements[3] = @elements[3], @elements[0]
							@elements[1], @elements[2] = @elements[2], @elements[1]
						end
						self
					end

					def rotate!(direction = :clockwise)
						case direction
						when :clockwise
							@elements = [@elements[2], @elements[0], @elements[3], @elements[1]]
						when :counterclockwise
							@elements = [@elements[1], @elements[3], @elements[0], @elements[2]]
						end
						update_temporal_orders!
						self
					end

					def complete?
						elements.size == QUAD_SIZE && elements.all?
					end

					def to_h
						{
							id: id,
							level: level,
							name: name,
							elements: elements.map(&:to_h),
							children_count: children.size,
							complete: complete?
						}
					end

					def inspect
						"<Quad: #{name} [#{level}] #{elements.size}/4 elements>"
					end

					private

					def validate_quad_size!
						return if elements.size <= QUAD_SIZE
						raise ArgumentError, "Quad can only contain #{QUAD_SIZE} elements, got #{elements.size}"
					end

					def update_temporal_orders!
						elements.each_with_index do |element, index|
							element.temporal_order = index + 1
						end
					end
				end
			end
		end
	end
end
