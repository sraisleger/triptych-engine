module WritersRoom
	module Engines
		module Dramatica
			module Illustration
				class IllustrationEngine
					attr_accessor :semantic_networks

					def initialize
						@semantic_networks = {}
						load_semantic_networks
					end

					def illustrate_storyform(storyform, context)
						{
							characters: illustrate_characters(storyform.objective_characters, context),
							scenes: generate_scene_structure(storyform.throughlines, context),
							thematic_statement: generate_thematic_statement(storyform, context)
						}
					end

					def illustrate_element(element, context)
						network = @semantic_networks[element.id]
						return default_illustration(element) unless network

						filtered = network.filter(context)
						filtered.map do |node|
							{
								concept: node.concept,
								description: node.description,
								examples: node.examples,
								appropriateness: node.calculate_fit(context)
							}
						end
					end

					def illustrate_characters(characters, context)
						characters.map do |character|
							{
								name: character.name,
								archetype: character.archetype,
								description: character.description,
								illustrations: illustrate_character_elements(character, context)
							}
						end
					end

					def generate_scene_structure(throughlines, context)
						scenes = []

						throughlines.each do |type, throughline|
							throughline.signposts.each_with_index do |signpost, act_index|
								scenes << {
									act: act_index + 1,
									throughline: type,
									signpost: signpost,
									domain: throughline.domain,
									beats: generate_beats_for_signpost(signpost, throughline, context)
								}
							end
						end

						scenes
					end

					def generate_thematic_statement(storyform, context)
						dynamics = storyform.dynamics
						critical = storyform.critical_element

						case dynamics.story_type
						when :tragedy
							"The inability to change leads to destruction"
						when :triumph
							"Growth and adaptation lead to success"
						when :personal_tragedy
							"Success without personal growth is hollow"
						when :personal_triumph
							"True victory comes from within"
						else
							"A story of transformation"
						end
					end

					private

					def load_semantic_networks
						load_temptation_network
						load_control_network
						load_faith_network
					end

					def load_temptation_network
						network = SemanticNetwork.new(
							element: { id: 'physics_obtaining_morality_temptation', name: 'Temptation' },
							nodes: [
								SemanticNode.new(
									concept: 'forbidden_fruit',
									description: 'Desire for something explicitly prohibited',
									examples: [
										'Eating from the Tree of Knowledge',
										'Opening Pandora\'s Box',
										'Breaking a sacred vow for personal gain'
									],
									tags: ['mythic', 'religious', 'classical'],
									relationships: [
										{ target: 'moral_fall', type: :causes },
										{ target: 'conscience', type: :antonym }
									]
								),
								SemanticNode.new(
									concept: 'devils_bargain',
									description: 'Trading moral integrity for power/success',
									examples: [
										'Selling soul for wealth (Faust)',
										'Compromising principles for career advancement',
										'Accepting dirty money to solve immediate problem'
									],
									tags: ['noir', 'crime', 'drama', 'faustian'],
									relationships: [
										{ target: 'corruption', type: :causes },
										{ target: 'faith', type: :prevents }
									]
								),
								SemanticNode.new(
									concept: 'shortcut',
									description: 'Taking easy path instead of right path',
									examples: [
										'Cheating on test instead of studying',
										'Stealing instead of earning',
										'Using performance-enhancing drugs'
									],
									tags: ['sports', 'academic', 'competitive', 'modern'],
									relationships: [
										{ target: 'guilt', type: :causes },
										{ target: 'discipline', type: :antonym }
									]
								)
							]
						)

						@semantic_networks['physics_obtaining_morality_temptation'] = network
					end

					def load_control_network
						network = SemanticNetwork.new(
							element: { id: 'physics_doing_approach_control', name: 'Control' },
							nodes: [
								SemanticNode.new(
									concept: 'micromanagement',
									description: 'Obsessive need to control every detail',
									examples: [
										'Detective who must solve case alone',
										'Parent who can\'t let child make mistakes',
										'Leader who won\'t delegate'
									],
									tags: ['noir', 'drama', 'psychological'],
									relationships: [
										{ target: 'trust_issues', type: :causes },
										{ target: 'surrender', type: :antonym }
									]
								),
								SemanticNode.new(
									concept: 'manipulation',
									description: 'Controlling others through deception',
									examples: [
										'Pulling strings behind the scenes',
										'Gaslighting to maintain power',
										'Strategic emotional manipulation'
									],
									tags: ['thriller', 'crime', 'psychological'],
									relationships: [
										{ target: 'isolation', type: :causes },
										{ target: 'authenticity', type: :antonym }
									]
								)
							]
						)

						@semantic_networks['physics_doing_approach_control'] = network
					end

					def load_faith_network
						network = SemanticNetwork.new(
							element: { id: 'physics_obtaining_morality_faith', name: 'Faith' },
							nodes: [
								SemanticNode.new(
									concept: 'belief_despite_evidence',
									description: 'Maintaining faith when logic says otherwise',
									examples: [
										'Believing in innocence despite damning evidence',
										'Faith in redemption of lost cause',
										'Trust in higher purpose during suffering'
									],
									tags: ['drama', 'spiritual', 'inspirational'],
									relationships: [
										{ target: 'hope', type: :enables },
										{ target: 'doubt', type: :antonym }
									]
								)
							]
						)

						@semantic_networks['physics_obtaining_morality_faith'] = network
					end

					def default_illustration(element)
						[
							{
								concept: element.name.downcase,
								description: "The element of #{element.name}",
								examples: ["Generic #{element.name} example"],
								appropriateness: 0.5
							}
						]
					end

					def illustrate_character_elements(character, context)
						illustrations = {}

						character.all_elements.each do |element_name|
							illustrations[element_name] = "Character demonstrates #{element_name}"
						end

						illustrations
					end

					def generate_beats_for_signpost(signpost, throughline, context)
						[
							{
								type: :establish,
								description: "Establish #{signpost} in #{throughline.domain} domain",
								function: :setup
							},
							{
								type: :explore,
								description: "Explore thematic territory of #{signpost}",
								function: :development
							},
							{
								type: :resolve,
								description: "Transition from #{signpost}",
								function: :transition
							}
						]
					end
				end
			end
		end
	end
end
