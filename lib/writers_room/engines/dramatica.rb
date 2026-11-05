require_relative 'dramatica/core/element'
require_relative 'dramatica/core/quad'
require_relative 'dramatica/core/domain_structure'
require_relative 'dramatica/core/story_dynamics'
require_relative 'dramatica/core/throughline'
require_relative 'dramatica/core/storyform'
require_relative 'dramatica/core/element_registry'
require_relative 'dramatica/core/quad_manager'

require_relative 'dramatica/characters/objective_character'
require_relative 'dramatica/characters/archetype_templates'

require_relative 'dramatica/generators/storyform_generator'

require_relative 'dramatica/illustration/semantic_network'
require_relative 'dramatica/illustration/illustration_engine'

require_relative 'divination/i_ching_data'
require_relative 'divination/tarot_data'
require_relative 'divination/timewave_data'
require_relative 'divination/cycle_data'
require_relative 'divination/history_data'
require_relative 'divination/hexagram_mapping'
require_relative 'divination/cosmological_clock'

require_relative 'dramatica/integration/universal_translator'
require_relative 'dramatica/integration/tarot_bridge'
require_relative 'dramatica/integration/i_ching_bridge'

require_relative 'tarot/alignment_resolver'
require_relative 'tarot/deck'
require_relative 'tarot/spread_builder'
require_relative 'tarot/journey_dealer'
require_relative 'tarot/spread_templates'
require_relative 'tarot/spread_engine'
require_relative 'tarot/static_storylines'

require_relative 'triptych/manifest_parser'
require_relative 'triptych/section_phase_mapper'
require_relative 'triptych/variation_resolver'
require_relative 'triptych/audio_narrative_bridge'

require_relative 'dramatica/dramatica_engine'

require_relative 'dramatica/examples/noir_tragedy_example'
require_relative 'dramatica/quick_start'

module WritersRoom
	module Engines
		module Dramatica
			VERSION = '1.0.0'

			def self.create_engine
				DramaticaEngine.new
			end

			def self.quick_start
				QuickStart
			end

			def self.version
				VERSION
			end

			def self.info
				{
					name: 'Dramatica Narrative Engine',
					version: VERSION,
					description: 'Problem-solving mind model for story generation',
					features: [
						'4-dimensional fractal structure (256 elements)',
						'12 story dynamics for structural variation',
						'4 throughline perspectives (I, You, We, They)',
						'Character archetype and complex character support',
						'Semantic illustration networks',
						'Cross-system integration (Tarot, I Ching)',
						'Multiple generation modes (Wizard, Expert, Discovery, Random)'
					],
					structure: {
						domains: 4,
						types: 16,
						variations: 64,
						elements: 256,
						possible_storyforms: 32_768
					}
				}
			end
		end
	end
end
