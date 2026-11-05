module WritersRoom
	module Engines
		module Dramatica
			class QuickStart
				def self.noir_tragedy
					engine = DramaticaEngine.new
					
					engine.generate(
						mode: :expert,
						dynamics: {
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
					)
				end

				def self.hero_triumph
					engine = DramaticaEngine.new
					
					engine.generate(
						mode: :expert,
						dynamics: {
							resolve: :change,
							growth: :start,
							approach: :doing,
							mental_sex: :male,
							driver: :action,
							limit: :timelock,
							outcome: :success,
							judgment: :good,
							overall_story_domain: :universe,
							main_character_domain: :psychology,
							impact_character_domain: :mind,
							relationship_domain: :physics
						}
					)
				end

				def self.redemption_story
					engine = DramaticaEngine.new
					
					engine.generate(
						mode: :expert,
						dynamics: {
							resolve: :change,
							growth: :stop,
							approach: :being,
							mental_sex: :female,
							driver: :decision,
							limit: :optionlock,
							outcome: :failure,
							judgment: :good,
							overall_story_domain: :psychology,
							main_character_domain: :mind,
							impact_character_domain: :physics,
							relationship_domain: :universe
						}
					)
				end

				def self.pyrrhic_victory
					engine = DramaticaEngine.new
					
					engine.generate(
						mode: :expert,
						dynamics: {
							resolve: :steadfast,
							growth: :start,
							approach: :doing,
							mental_sex: :male,
							driver: :action,
							limit: :timelock,
							outcome: :success,
							judgment: :bad,
							overall_story_domain: :physics,
							main_character_domain: :universe,
							impact_character_domain: :psychology,
							relationship_domain: :mind
						}
					)
				end

				def self.random
					engine = DramaticaEngine.new
					engine.generate(mode: :random)
				end

				def self.all_story_types
					{
						triumph: hero_triumph,
						tragedy: noir_tragedy,
						personal_triumph: redemption_story,
						personal_tragedy: pyrrhic_victory
					}
				end

				def self.demo
					puts "=" * 80
					puts "DRAMATICA QUICK START TEMPLATES"
					puts "=" * 80
					puts

					templates = {
						'Noir Tragedy' => noir_tragedy,
						'Hero Triumph' => hero_triumph,
						'Redemption Story' => redemption_story,
						'Pyrrhic Victory' => pyrrhic_victory
					}

					templates.each do |name, result|
						puts "\n#{name}:"
						puts "-" * 80
						puts result[:storyform].summary
						puts
					end

					puts "=" * 80
				end
			end
		end
	end
end
