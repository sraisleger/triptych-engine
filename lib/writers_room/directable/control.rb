module WritersRoom
	module Directable
		class Control
			attr_reader :name, :description, :type, :scale, :range_anchors, :tags

			def initialize(definition)
				@name = definition[:control]
				@description = definition[:description]
				@type = definition[:type].to_sym
				@scale = parse_scale(definition[:scale])
				@range_anchors = definition[:range] || {}
				@tags = (definition[:tags] || []).map(&:to_sym)
			end

			def to_prompt_fragment(value)
				# Generate compact prompt fragment for character system prompt
				<<~FRAGMENT.strip
					[CONTROL: #{@name} = #{value}]
					#{@description}
					Range: #{format_range_anchors_compact}
					Apply this modulation to your character's speech and behavior.
				FRAGMENT
			end

			def serialize
				{
					control: @name,
					description: @description,
					type: @type,
					scale: @scale,
					range: @range_anchors,
					tags: @tags
				}
			end

			private

			def parse_scale(scale_def)
				case scale_def
				when Range
					scale_def
				when String
					if scale_def =~ /^(-?\d+(?:\.\d+)?)\.\.(-?\d+(?:\.\d+)?)$/
						Range.new($1.include?('.') ? $1.to_f : $1.to_i,
								 $2.include?('.') ? $2.to_f : $2.to_i)
					else
						0..10
					end
				else
					0..10
				end
			end

			def format_range_anchors_compact
				@range_anchors.map { |v, desc| "#{v}=#{desc}" }.join("; ")
			end
		end
	end
end
