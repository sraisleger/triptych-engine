return if defined?(WritersRoom::Directable)

require_relative "directable/control"
require_relative "directable/control_registry"
require_relative "directable/prompt_builder"
require_relative "directable/preset"

module WritersRoom
	module Directable
		CONTROLS_YAML = File.expand_path("../../config/writers_room.controls.yml", __dir__)

		def self.registry
			@registry ||= ControlRegistry.new.load_from_file(CONTROLS_YAML)
		end

		def self.builder
			PromptBuilder.new(registry)
		end

		def self.presets
			@presets ||= {
				detective: Preset.new(
					name: "Detective",
					description: "Analytical, observant, slightly cynical",
					control_values: {
						"Certainty" => 0.3,
						"Cynicism" => 6,
						"Gravitas" => 7,
						"Jargon" => 4
					}
				),
				scientist: Preset.new(
					name: "Scientist",
					description: "Precise, analytical, loves details",
					control_values: {
						"Jargon" => 7,
						"Certainty" => 0.2,
						"Granularity" => 7,
						"Enthusiasm" => 6
					}
				),
				mentor: Preset.new(
					name: "Mentor",
					description: "Wise, patient, supportive",
					control_values: {
						"Empathy" => 8,
						"Certainty" => 0.5,
						"Granularity" => 6,
						"Gravitas" => 6
					}
				),
				rebel: Preset.new(
					name: "Rebel",
					description: "Cynical, direct, challenges authority",
					control_values: {
						"Cynicism" => 8,
						"Certainty" => 0.8,
						"Gravitas" => 2,
						"Enthusiasm" => 7
					}
				),
				comedian: Preset.new(
					name: "Comedian",
					description: "Witty, playful, uses humor",
					control_values: {
						"Whimsy" => 9,
						"Enthusiasm" => 7,
						"Tangentiality" => 6,
						"Empathy" => 7
					}
				)
			}
		end
	end
end
