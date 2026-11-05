module WritersRoom
	module Engines
		module Dramatica
			module Core
				class DomainStructure
					DOMAINS = {
						universe: {
							name: 'Universe',
							category: :external_state,
							description: 'External situations and circumstances',
							types: {
								past: 'Past',
								progress: 'Progress',
								present: 'Present',
								future: 'Future'
							}
						},
						physics: {
							name: 'Physics',
							category: :external_process,
							description: 'External activities and processes',
							types: {
								understanding: 'Understanding',
								doing: 'Doing',
								obtaining: 'Obtaining',
								learning: 'Learning'
							}
						},
						mind: {
							name: 'Mind',
							category: :internal_state,
							description: 'Internal fixed attitudes',
							types: {
								memory: 'Memory',
								preconscious: 'Preconscious',
								conscious: 'Conscious',
								subconscious: 'Subconscious'
							}
						},
						psychology: {
							name: 'Psychology',
							category: :internal_process,
							description: 'Internal mental processes',
							types: {
								conceptualizing: 'Conceptualizing',
								being: 'Being',
								conceiving: 'Conceiving',
								becoming: 'Becoming'
							}
						}
					}.freeze

					VARIATIONS = {
						physics: {
							understanding: {
								learning: ['Contemplation', 'Interpretation', 'Rationalization', 'Speculation'],
								doing: ['Experience', 'Skill', 'Enlightenment', 'Wisdom'],
								obtaining: ['Comprehension', 'Induction', 'Deduction', 'Awareness'],
								learning_alt: ['Knowledge', 'Thought', 'Ability', 'Desire']
							},
							doing: {
								understanding: ['Instinct', 'Conditioning', 'Sense of Self', 'Situation'],
								obtaining: ['Approach', 'Self-Interest', 'Morality', 'Attitude'],
								learning: ['Developing a Plan', 'Playing a Role', 'Changing Ones Nature', 'Conceiving an Idea'],
								doing_alt: ['Manner', 'Motivation', 'Purpose', 'Methodology']
							},
							obtaining: {
								understanding: ['Effect', 'Cause', 'Proven', 'Unproven'],
								doing: ['Attempt', 'Strategy', 'Analysis', 'Hunch'],
								learning: ['Ending', 'Unending', 'Preconception', 'Openness'],
								obtaining_alt: ['Result', 'Process', 'Evaluation', 'Expectation']
							},
							learning: {
								understanding: ['Actuality', 'Perception', 'Aware', 'Self-Aware'],
								doing: ['Potentiality', 'Probability', 'Possibility', 'Certainty'],
								obtaining: ['Projection', 'Speculation', 'Interdiction', 'Prediction'],
								learning_alt: ['State of Being', 'Sense of Self', 'Circumstances', 'Situation']
							}
						},
						universe: {
							past: ['Progress', 'Present', 'Future', 'Past'],
							progress: ['Future', 'Past', 'Present', 'Progress'],
							present: ['Past', 'Progress', 'Future', 'Present'],
							future: ['Present', 'Past', 'Progress', 'Future']
						},
						mind: {
							memory: ['Preconscious', 'Conscious', 'Subconscious', 'Memory'],
							preconscious: ['Conscious', 'Subconscious', 'Memory', 'Preconscious'],
							conscious: ['Subconscious', 'Memory', 'Preconscious', 'Conscious'],
							subconscious: ['Memory', 'Preconscious', 'Conscious', 'Subconscious']
						},
						psychology: {
							conceptualizing: ['Being', 'Conceiving', 'Becoming', 'Conceptualizing'],
							being: ['Conceiving', 'Becoming', 'Conceptualizing', 'Being'],
							conceiving: ['Becoming', 'Conceptualizing', 'Being', 'Conceiving'],
							becoming: ['Conceptualizing', 'Being', 'Conceiving', 'Becoming']
						}
					}.freeze

					ELEMENTS = {
						physics: {
							obtaining: {
								morality: {
									faith: { spatial_role: :potential, temporal_order: 1 },
									conscience: { spatial_role: :resistance, temporal_order: 2 },
									temptation: { spatial_role: :current, temporal_order: 3 },
									disbelief: { spatial_role: :outcome, temporal_order: 4 }
								},
								approach: {
									attitude: { spatial_role: :potential, temporal_order: 1 },
									approach: { spatial_role: :resistance, temporal_order: 2 },
									self_interest: { spatial_role: :current, temporal_order: 3 },
									morality: { spatial_role: :outcome, temporal_order: 4 }
								}
							},
							doing: {
								motivation: {
									pursuit: { spatial_role: :potential, temporal_order: 1 },
									avoid: { spatial_role: :resistance, temporal_order: 2 },
									consider: { spatial_role: :current, temporal_order: 3 },
									reconsider: { spatial_role: :outcome, temporal_order: 4 }
								},
								methodology: {
									proaction: { spatial_role: :potential, temporal_order: 1 },
									reaction: { spatial_role: :resistance, temporal_order: 2 },
									certainty: { spatial_role: :current, temporal_order: 3 },
									potentiality: { spatial_role: :outcome, temporal_order: 4 }
								},
								evaluation: {
									effect: { spatial_role: :potential, temporal_order: 1 },
									cause: { spatial_role: :resistance, temporal_order: 2 },
									proven: { spatial_role: :current, temporal_order: 3 },
									unproven: { spatial_role: :outcome, temporal_order: 4 }
								},
								purpose: {
									knowledge: { spatial_role: :potential, temporal_order: 1 },
									thought: { spatial_role: :resistance, temporal_order: 2 },
									actuality: { spatial_role: :current, temporal_order: 3 },
									perception: { spatial_role: :outcome, temporal_order: 4 }
								}
							}
						}
					}.freeze

					def self.domain_names
						DOMAINS.keys
					end

					def self.domain_info(domain)
						DOMAINS[domain]
					end

					def self.types_for_domain(domain)
						DOMAINS[domain][:types].keys
					end

					def self.type_name(domain, type)
						DOMAINS[domain][:types][type]
					end

					def self.variations_for_type(domain, type)
						VARIATIONS.dig(domain, type) || []
					end

					def self.elements_for_variation(domain, type, variation)
						ELEMENTS.dig(domain, type, variation) || {}
					end

					def self.all_domains
						DOMAINS.keys
					end

					def self.all_types
						DOMAINS.flat_map { |_, info| info[:types].keys }
					end
				end
			end
		end
	end
end
