module WritersRoom
	module Engines
		module Dramatica
			module Examples
				class NoirTragedyExample
					def self.generate
						engine = DramaticaEngine.new

						dynamics = {
							resolve: :steadfast,
							growth: :stop,
							approach: :doing,
							mental_sex: :male,
							driver: :action,
							limit: :optionlock,
							outcome: :failure,
							judgment: :bad,
							overall_story_domain: :physics,
							main_character_domain: :mind,
							impact_character_domain: :psychology,
							relationship_domain: :universe
						}

						result = engine.generate(
							mode: :expert,
							dynamics: dynamics
						)

						storyform = result[:storyform]

						context = {
							genre: 'noir',
							setting: '1940s Los Angeles',
							tone: 'cynical',
							style: 'hardboiled'
						}

						illustrated = engine.illustrate(storyform, context)

						{
							title: 'The Last Case',
							storyform: storyform,
							illustrated: illustrated,
							analysis: analyze_storyform(storyform)
						}
					end

					def self.analyze_storyform(storyform)
						{
							story_type: storyform.story_type,
							character_arc: character_arc_description(storyform),
							thematic_core: thematic_analysis(storyform),
							structural_notes: structural_notes(storyform)
						}
					end

					def self.character_arc_description(storyform)
						case storyform.dynamics.resolve
						when :steadfast
							"Main character remains fixed in their worldview, leading to their downfall"
						when :change
							"Main character transforms, but too late to prevent tragedy"
						end
					end

					def self.thematic_analysis(storyform)
						critical = storyform.critical_element

						if critical
							"Story explores #{critical.name} as the central problem, " \
							"manifesting in the #{critical.domain} domain through #{critical.type} concerns"
						else
							"Thematic core to be determined"
						end
					end

					def self.structural_notes(storyform)
						[
							"Four-act structure with signposts in each throughline",
							"Overall Story (#{storyform.overall_story&.domain}): External investigation",
							"Main Character (#{storyform.main_character&.domain}): Internal struggle",
							"Impact Character (#{storyform.impact_character&.domain}): Alternative perspective",
							"Relationship (#{storyform.relationship&.domain}): Doomed romance"
						]
					end

					def self.print_example
						example = generate

						puts "=" * 80
						puts "DRAMATICA NOIR TRAGEDY EXAMPLE"
						puts "=" * 80
						puts
						puts "Title: #{example[:title]}"
						puts
						puts example[:storyform].summary
						puts
						puts "ANALYSIS"
						puts "-" * 80
						puts "Story Type: #{example[:analysis][:story_type]}"
						puts
						puts "Character Arc:"
						puts "  #{example[:analysis][:character_arc]}"
						puts
						puts "Thematic Core:"
						puts "  #{example[:analysis][:thematic_core]}"
						puts
						puts "Structural Notes:"
						example[:analysis][:structural_notes].each do |note|
							puts "  - #{note}"
						end
						puts
						puts "=" * 80
					end
				end
			end
		end
	end
end
