module WritersRoom
	module Directable
		class PromptBuilder
			attr_reader :registry, :base_prompt, :active_controls

			def initialize(registry)
				@registry = registry
				@base_prompt = ""
				@active_controls = {}
			end

			def prompt(text)
				@base_prompt = text
				self
			end

			def with(control_name, value)
				control = @registry.get(control_name)
				raise "Unknown control: #{control_name}" unless control

				@active_controls[control_name] = { control: control, value: value }
				self
			end

			def build
				return @base_prompt if @active_controls.empty?

				control_fragments = @active_controls.values.map do |entry|
					entry[:control].to_prompt_fragment(entry[:value])
				end

				<<~PROMPT
					#{@base_prompt}

					--- PERFORMANCE CONTROLS ---
					#{control_fragments.join("\n\n")}
					--- END CONTROLS ---

					Apply these controls to modulate your character's performance.
				PROMPT
			end

			def to_h
				{
					prompt: @base_prompt,
					controls: @active_controls.transform_values { |e|
						{
							control: e[:control].name,
							value: e[:value],
							description: e[:control].description
						}
					}
				}
			end
		end
	end
end
