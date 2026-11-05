module WritersRoom
	module Engines
		module Dramatica
			module Core
				class QuadManager
					attr_reader :quads_by_id, :quads_by_level

					def initialize
						@quads_by_id = {}
						@quads_by_level = {
							domain: [],
							type: [],
							variation: [],
							element: []
						}
					end

					def create_quad(id:, level:, name:, elements: [])
						quad = Quad.new(
							id: id,
							level: level,
							name: name,
							elements: elements
						)
						register_quad(quad)
						quad
					end

					def find_quad(id)
						quads_by_id[id]
					end

					def quads_at_level(level)
						quads_by_level[level] || []
					end

					def all_quads
						quads_by_id.values
					end

					def flip_quad(quad_id, axis = :horizontal)
						quad = find_quad(quad_id)
						return unless quad

						quad.flip!(axis)
						propagate_flip_to_children(quad, axis)
					end

					def rotate_quad(quad_id, direction = :clockwise)
						quad = find_quad(quad_id)
						return unless quad

						quad.rotate!(direction)
						propagate_rotation_to_children(quad, direction)
					end

					def encode_quads_for_dynamics(dynamics)
						case dynamics.resolve
						when :change
							apply_change_encoding
						when :steadfast
							apply_steadfast_encoding
						end

						case dynamics.growth
						when :stop
							apply_stop_encoding
						when :start
							apply_start_encoding
						end
					end

					private

					def register_quad(quad)
						@quads_by_id[quad.id] = quad
						@quads_by_level[quad.level] << quad
					end

					def propagate_flip_to_children(quad, axis)
						quad.children.each do |child|
							child.flip!(axis)
							propagate_flip_to_children(child, axis)
						end
					end

					def propagate_rotation_to_children(quad, direction)
						quad.children.each do |child|
							child.rotate!(direction)
							propagate_rotation_to_children(child, direction)
						end
					end

					def apply_change_encoding
					end

					def apply_steadfast_encoding
					end

					def apply_stop_encoding
					end

					def apply_start_encoding
					end
				end
			end
		end
	end
end
