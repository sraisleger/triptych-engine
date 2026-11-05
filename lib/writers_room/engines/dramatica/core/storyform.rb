module WritersRoom
	module Engines
		module Dramatica
			module Core
				class Storyform
					attr_accessor :id, :dynamics, :critical_element, :structure,
					              :throughlines, :objective_characters, :metadata

					def initialize(
						id:,
						dynamics:,
						critical_element: nil,
						structure: {},
						throughlines: {},
						objective_characters: [],
						metadata: {}
					)
						@id = id
						@dynamics = dynamics
						@critical_element = critical_element
						@structure = structure
						@throughlines = throughlines
						@objective_characters = objective_characters
						@metadata = metadata
					end

					def complete?
						dynamics.complete? &&
							critical_element &&
							throughlines.size == 4 &&
							throughlines.values.all?(&:complete?)
					end

					def overall_story
						throughlines[:overall]
					end

					def main_character
						throughlines[:main]
					end

					def impact_character
						throughlines[:impact]
					end

					def relationship
						throughlines[:relationship]
					end

					def story_type
						dynamics.story_type
					end

					def domains
						structure[:domains] || []
					end

					def types
						structure[:types] || []
					end

					def variations
						structure[:variations] || []
					end

					def elements
						structure[:elements] || []
					end

					def protagonist
						objective_characters.find { |c| c.archetype == :protagonist }
					end

					def antagonist
						objective_characters.find { |c| c.archetype == :antagonist }
					end

					def character_by_name(name)
						objective_characters.find { |c| c.name == name }
					end

					def characters_with_element(element_name)
						objective_characters.select { |c| c.has_element?(element_name) }
					end

					def add_character(character)
						@objective_characters << character
					end

					def to_h
						{
							id: id,
							story_type: story_type,
							dynamics: dynamics.to_h,
							critical_element: critical_element&.to_h,
							throughlines: throughlines.transform_values(&:to_h),
							objective_characters: objective_characters.map(&:to_h),
							structure_summary: {
								domains: domains.size,
								types: types.size,
								variations: variations.size,
								elements: elements.size
							},
							complete: complete?,
							metadata: metadata
						}
					end

					def summary
						<<~SUMMARY
							Storyform: #{id}
							Type: #{story_type}
							
							Dynamics:
							  Character: #{dynamics.resolve}/#{dynamics.growth}/#{dynamics.approach}
							  Plot: #{dynamics.driver}/#{dynamics.limit}/#{dynamics.outcome}/#{dynamics.judgment}
							
							Critical Element: #{critical_element&.name || 'Not set'}
							  Path: #{critical_element&.full_path || 'N/A'}
							
							Throughlines:
							  Overall Story: #{overall_story&.domain} (#{overall_story&.perspective})
							  Main Character: #{main_character&.domain} (#{main_character&.perspective})
							  Impact Character: #{impact_character&.domain} (#{impact_character&.perspective})
							  Relationship: #{relationship&.domain} (#{relationship&.perspective})
							
							Characters: #{objective_characters.size}
							  Archetypal: #{objective_characters.count(&:archetypal?)}
							  Complex: #{objective_characters.count(&:complex?)}
							
							Complete: #{complete? ? 'Yes' : 'No'}
						SUMMARY
					end

					def inspect
						"<Storyform: #{id} [#{story_type}] #{complete? ? 'Complete' : 'Incomplete'}>"
					end
				end
			end
		end
	end
end
