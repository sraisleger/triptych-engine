module WritersRoom
	module Engines
		module Dramatica
			module Characters
				class ObjectiveCharacter
					attr_accessor :name, :archetype, :elements, :description, :role

					ARCHETYPES = [
						:protagonist,
						:antagonist,
						:guardian,
						:contagonist,
						:reason,
						:emotion,
						:sidekick,
						:skeptic
					].freeze

					ELEMENT_SETS = [:motivations, :methodologies, :evaluations, :purposes].freeze

					def initialize(name:, archetype: nil, elements: {}, description: nil, role: nil)
						@name = name
						@archetype = archetype
						@elements = elements
						@description = description
						@role = role

						validate_archetype! if archetype
					end

					def archetypal?
						!archetype.nil?
					end

					def complex?
						!archetypal?
					end

					def motivations
						elements[:motivations] || []
					end

					def methodologies
						elements[:methodologies] || []
					end

					def evaluations
						elements[:evaluations] || []
					end

					def purposes
						elements[:purposes] || []
					end

					def all_elements
						[motivations, methodologies, evaluations, purposes].flatten
					end

					def element_count
						all_elements.size
					end

					def has_element?(element_name)
						all_elements.any? { |e| e.to_s.downcase == element_name.to_s.downcase }
					end

					def to_h
						{
							name: name,
							archetype: archetype,
							archetypal: archetypal?,
							description: description,
							role: role,
							elements: {
								motivations: motivations,
								methodologies: methodologies,
								evaluations: evaluations,
								purposes: purposes
							},
							element_count: element_count
						}
					end

					def inspect
						"<Character: #{name} [#{archetype || 'complex'}] #{element_count} elements>"
					end

					private

					def validate_archetype!
						return if ARCHETYPES.include?(archetype)
						raise ArgumentError, "Invalid archetype: #{archetype}. Must be one of #{ARCHETYPES.join(', ')}"
					end
				end
			end
		end
	end
end
