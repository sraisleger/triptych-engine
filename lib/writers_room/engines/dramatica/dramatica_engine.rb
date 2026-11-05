module WritersRoom
	module Engines
		module Dramatica
			class DramaticaEngine
				attr_reader :generator, :illustration_engine, :tarot_bridge, :i_ching_bridge, :translator

				def initialize
					@generator = Generators::StoryformGenerator.new
					@illustration_engine = Illustration::IllustrationEngine.new
					@tarot_bridge = Integration::TarotBridge.new
					@i_ching_bridge = Integration::IChingBridge.new
					@translator = Integration::UniversalTranslator.new
				end

				def generate(options = {})
					mode = options[:mode] || :wizard
					dynamics = options[:dynamics] || {}
					critical_element = options[:critical_element]

					case mode
					when :random
						generate_random
					when :wizard
						generate_with_wizard(dynamics, critical_element)
					when :expert
						generate_with_expert(dynamics, critical_element)
					when :discovery
						generate_for_discovery(dynamics)
					else
						generate_with_wizard(dynamics, critical_element)
					end
				end

				def generate_random
					storyform = @generator.generate_random_storyform
					{
						storyform: storyform,
						summary: storyform.summary,
						mode: :random
					}
				end

				def generate_with_wizard(partial_dynamics, preferred_element = nil)
					completed_dynamics = complete_dynamics_interactively(partial_dynamics)
					storyform = @generator.generate_storyform(completed_dynamics, preferred_element)

					{
						storyform: storyform,
						summary: storyform.summary,
						mode: :wizard,
						questions_asked: dynamics_to_questions(completed_dynamics)
					}
				end

				def generate_with_expert(dynamics, critical_element)
					storyform = @generator.generate_storyform(dynamics, critical_element)

					{
						storyform: storyform,
						summary: storyform.summary,
						mode: :expert
					}
				end

				def generate_for_discovery(base_dynamics)
					variations = generate_variations(base_dynamics)

					{
						base_storyform: @generator.generate_storyform(base_dynamics),
						variations: variations,
						mode: :discovery,
						variation_count: variations.size
					}
				end

				def illustrate(storyform, context = {})
					default_context = {
						genre: 'drama',
						setting: 'contemporary',
						tone: 'serious',
						style: 'realistic'
					}

					merged_context = default_context.merge(context)
					@illustration_engine.illustrate_storyform(storyform, merged_context)
				end

				def apply_tarot(storyform, tarot_spread)
					@tarot_bridge.apply_tarot_themes(storyform, tarot_spread)
				end

				def apply_i_ching(storyform, question)
					@i_ching_bridge.consult_i_ching_for_story(storyform, question)
				end

				def translate(from_system, to_system, concept)
					@translator.translate(from_system, to_system, concept)
				end

				def explain_system
					<<~EXPLANATION
						# Dramatica Narrative Engine
						
						## Core Philosophy
						Dramatica models story as a problem-solving mind with four perspectives:
						- Overall Story (They): Objective plot
						- Main Character (I): Subjective experience
						- Impact Character (You): Alternative perspective
						- Relationship (We): Emotional connection
						
						## Structure
						- 4 Domains (Universe, Physics, Mind, Psychology)
						- 16 Types (4 per Domain)
						- 64 Variations (4 per Type)
						- 256 Elements (4 per Variation)
						
						## Story Dynamics
						Character Dynamics:
						- Resolve: Change or Steadfast
						- Growth: Stop or Start
						- Approach: Do-er or Being
						- Mental Sex: Male or Female
						
						Plot Dynamics:
						- Driver: Action or Decision
						- Limit: Timelock or Optionlock
						- Outcome: Success or Failure
						- Judgment: Good or Bad
						
						## Generation Modes
						1. **Wizard**: Guided question-based generation
						2. **Expert**: Direct structural manipulation
						3. **Discovery**: Explore variations
						4. **Random**: Complete random generation
						
						## Integration
						- Tarot Bridge: Map suits to domains
						- I Ching Bridge: 64 hexagrams to 64 variations
						- Universal Translator: Cross-system mapping
						
						#{@translator.explain_isomorphism}
					EXPLANATION
				end

				private

				def complete_dynamics_interactively(partial)
					partial.dup
				end

				def dynamics_to_questions(dynamics)
					[
						"Does your main character change or remain steadfast? #{dynamics[:resolve]}",
						"Does your story succeed or fail? #{dynamics[:outcome]}",
						"Is the outcome good or bad? #{dynamics[:judgment]}"
					]
				end

				def generate_variations(base_dynamics)
					variations = []

					Core::StoryDynamics::RESOLVE_OPTIONS.each do |resolve|
						modified = base_dynamics.merge(resolve: resolve)
						variations << {
							dynamics: modified,
							storyform: @generator.generate_storyform(modified),
							changed_dynamic: :resolve,
							value: resolve
						}
					end

					variations.take(5)
				end
			end
		end
	end
end
