module WritersRoom
	module Engines
		module Dramatica
			module Characters
				class ArchetypeTemplates
					TEMPLATES = {
						protagonist: {
							motivations: [:pursuit, :consider],
							methodologies: [:proaction, :certainty],
							evaluations: [:effect, :proven],
							purposes: [:knowledge, :actuality],
							description: 'Pursues the goal and considers all options',
							narrative_function: 'Drives story forward toward goal'
						},
						antagonist: {
							motivations: [:avoid, :reconsider],
							methodologies: [:reaction, :potentiality],
							evaluations: [:cause, :unproven],
							purposes: [:thought, :perception],
							description: 'Avoids the goal and causes reconsideration',
							narrative_function: 'Creates obstacles and opposition'
						},
						guardian: {
							motivations: [:help, :conscience],
							methodologies: [:support, :control],
							evaluations: [:proven, :faith],
							purposes: [:actuality, :protection],
							description: 'Helps and provides moral guidance',
							narrative_function: 'Mentor and moral compass'
						},
						contagonist: {
							motivations: [:hinder, :temptation],
							methodologies: [:oppose, :uncontrolled],
							evaluations: [:unproven, :disbelief],
							purposes: [:perception, :chaos],
							description: 'Hinders progress and tempts toward wrong path',
							narrative_function: 'Creates complications and misdirection'
						},
						reason: {
							motivations: [:logic, :control],
							methodologies: [:analysis, :deduction],
							evaluations: [:proven, :rational],
							purposes: [:knowledge, :understanding],
							description: 'Approaches problems logically and analytically',
							narrative_function: 'Voice of logic and reason'
						},
						emotion: {
							motivations: [:feeling, :uncontrolled],
							methodologies: [:intuition, :hunch],
							evaluations: [:test, :faith],
							purposes: [:desire, :self_aware],
							description: 'Approaches problems emotionally and intuitively',
							narrative_function: 'Voice of emotion and instinct'
						},
						sidekick: {
							motivations: [:support, :faith],
							methodologies: [:help, :loyalty],
							evaluations: [:trust, :belief],
							purposes: [:friendship, :support],
							description: 'Faithful supporter who believes in the protagonist',
							narrative_function: 'Loyal companion and support'
						},
						skeptic: {
							motivations: [:oppose, :disbelief],
							methodologies: [:question, :doubt],
							evaluations: [:test, :unproven],
							purposes: [:truth, :verification],
							description: 'Questions everything and demands proof',
							narrative_function: 'Voice of doubt and critical thinking'
						}
					}.freeze

					def self.create_archetypal_character(archetype, name:, description: nil)
						template = TEMPLATES[archetype]
						raise ArgumentError, "Unknown archetype: #{archetype}" unless template

						ObjectiveCharacter.new(
							name: name,
							archetype: archetype,
							elements: {
								motivations: template[:motivations],
								methodologies: template[:methodologies],
								evaluations: template[:evaluations],
								purposes: template[:purposes]
							},
							description: description || template[:description],
							role: template[:narrative_function]
						)
					end

					def self.template_for(archetype)
						TEMPLATES[archetype]
					end

					def self.all_archetypes
						TEMPLATES.keys
					end

					def self.archetype_description(archetype)
						TEMPLATES.dig(archetype, :description)
					end

					def self.archetype_function(archetype)
						TEMPLATES.dig(archetype, :narrative_function)
					end

					def self.opposing_pairs
						{
							protagonist: :antagonist,
							guardian: :contagonist,
							reason: :emotion,
							sidekick: :skeptic
						}
					end

					def self.opposite_of(archetype)
						opposing_pairs[archetype] || opposing_pairs.key(archetype)
					end
				end
			end
		end
	end
end
