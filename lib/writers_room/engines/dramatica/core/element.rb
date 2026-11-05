module WritersRoom
	module Engines
		module Dramatica
			module Core
				class Element
					attr_accessor :id, :name, :domain, :type, :variation, :level,
					              :quad_position, :spatial_role, :temporal_order,
					              :parent_variation, :parent_type, :parent_domain

					SPATIAL_ROLES = [:potential, :resistance, :current, :outcome].freeze
					TEMPORAL_ORDERS = [1, 2, 3, 4].freeze

					def initialize(
						id:,
						name:,
						domain:,
						type:,
						variation:,
						level: :element,
						quad_position: 1,
						spatial_role: :potential,
						temporal_order: 1
					)
						@id = id
						@name = name
						@domain = domain
						@type = type
						@variation = variation
						@level = level
						@quad_position = quad_position
						@spatial_role = spatial_role
						@temporal_order = temporal_order

						@parent_variation = variation
						@parent_type = type
						@parent_domain = domain
					end

					def prco_position
						spatial_role
					end

					def sequence_position
						temporal_order
					end

					def full_path
						"#{domain}/#{type}/#{variation}/#{name}"
					end

					def quad_coordinates
						{
							domain: domain,
							type: type,
							variation: variation,
							element: name,
							position: quad_position
						}
					end

					def to_h
						{
							id: id,
							name: name,
							domain: domain,
							type: type,
							variation: variation,
							level: level,
							quad_position: quad_position,
							spatial_role: spatial_role,
							temporal_order: temporal_order,
							full_path: full_path
						}
					end

					def inspect
						"<Element: #{name} [#{domain}/#{type}/#{variation}] PRCO:#{spatial_role} Seq:#{temporal_order}>"
					end
				end
			end
		end
	end
end
