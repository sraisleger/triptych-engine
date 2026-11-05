module WritersRoom
	module Directable
		class Preset
			attr_reader :name, :description, :control_values, :tags

			def initialize(name:, description:, control_values:, tags: [])
				@name = name
				@description = description
				@control_values = control_values
				@tags = tags
			end

			def apply_to(builder)
				@control_values.each do |control_name, value|
					builder.with(control_name, value)
				end
				builder
			end

			def to_h
				{
					name: @name,
					description: @description,
					controls: @control_values,
					tags: @tags
				}
			end
		end
	end
end
