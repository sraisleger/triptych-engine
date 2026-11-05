module WritersRoom
	module Engines
		module Dramatica
			module Integration
				class TarotBridge
					attr_reader :translator, :data

					def initialize
						@translator = UniversalTranslator.new
						@data = WritersRoom::Engines::Divination::TarotData
					end

					def apply_tarot_themes(storyform, tarot_spread)
						themed_throughlines = theme_throughlines(storyform.throughlines, tarot_spread)

						storyform.throughlines = themed_throughlines
						storyform.metadata[:tarot_influence] = tarot_spread
						storyform
					end

					def select_character_elements_via_tarot(character, tarot_cards)
						suggested_elements = tarot_cards.flat_map do |card|
							tarot_to_element_mapping(card)
						end

						character.elements = build_elements_from_suggestions(suggested_elements)
						character
					end

					def domain_for_tarot_suit(suit)
						translator.tarot_suit_to_domain(suit)
					end

					def tarot_suit_for_domain(domain)
						translator.domain_to_tarot_suit(domain)
					end

					def draw_spread(spread_type = :cross, reversed = true)
						cards = @data.all_cards.shuffle
						case spread_type
						when :cross
							{
								overall_story: enrich_card(cards.shift, reversed),
								main_character: enrich_card(cards.shift, reversed),
								impact_character: enrich_card(cards.shift, reversed),
								relationship: enrich_card(cards.shift, reversed)
							}
						when :storyline
							{
								setting: enrich_card(find_card(@data.storyline_cards[:settings].sample), reversed),
								protagonist: enrich_card(find_card(@data.storyline_cards[:protagonists].sample), reversed),
								antagonist: enrich_card(find_card(@data.storyline_cards[:antagonists].sample), reversed),
								fate: enrich_card(find_card(@data.storyline_cards[:fates].sample), reversed),
								quality: enrich_card(find_card(@data.storyline_cards[:qualities].sample), reversed),
								act1: enrich_card(@data.minor_arcana.sample, reversed),
								act2: enrich_card(@data.minor_arcana.sample, reversed),
								act3: enrich_card(@data.minor_arcana.sample, reversed)
							}
						when :single
							enrich_card(cards.shift, reversed)
						else
							enrich_card(cards.shift, reversed)
						end
					end

					def card_for_character(character_name)
						@data.find_by_name(character_name)
					end

					def mbti_for_court_card(card_name)
						@data.mbti_for_card(card_name)
					end

					def astrology_for_sign(sign)
						@data.astrology_for_sign(sign)
					end

					private

					def theme_throughlines(throughlines, tarot_spread)
						throughlines.transform_values do |throughline|
							card = tarot_spread_card_for_throughline(tarot_spread, throughline.type)
							next throughline unless card

							tarot_energy = extract_tarot_energy(card)
							illustration_hints = generate_illustration_hints(card, throughline)

							throughline.progressions[:tarot_energy] = tarot_energy
							throughline.progressions[:illustration_hints] = illustration_hints
							throughline
						end
					end

					def tarot_spread_card_for_throughline(spread, throughline_type)
						return nil unless spread.respond_to?(:cards)

						case throughline_type
						when :overall
							spread.cards[:overall_story]
						when :main
							spread.cards[:main_character]
						when :impact
							spread.cards[:impact_character]
						when :relationship
							spread.cards[:relationship]
						end
					end

					def extract_tarot_energy(card)
						{
							card_name: card[:name],
							suit: card[:suit],
							rank: card[:rank],
							orientation: card[:reversed] ? :reversed : :upright,
							energy: card[:reversed] ? 'blocked' : 'flowing',
							keywords: card[:keywords] || [],
							meanings: card[:reversed] ? (card[:reversed_meanings] || []) : (card[:upright] || []),
							advice: card[:advice] || []
						}
					end

					def generate_illustration_hints(card, throughline)
						suit_info = @data.suit_mapping(card[:suit]&.to_sym) || {}
						element = suit_info[:element] || 'spirit'
						[
							"Infuse #{throughline.domain} scenes with #{element} energy (#{card[:suit]})",
							"Emphasize #{card[:keywords]&.first(3)&.join(', ') || 'transformation'} themes",
							"Use #{card[:reversed] ? 'shadow' : 'illuminated'} tone in this throughline",
							"Card: #{card[:name]} — #{card[:reversed] ? 'Reversed' : 'Upright'}"
						]
					end

					def tarot_to_element_mapping(card)
						keywords = card[:keywords] || []
						case card[:suit]&.to_sym
						when :cups
							[:feeling, :emotion, :intuition] + keywords.first(2).map(&:to_sym)
						when :wands
							[:action, :passion, :doing] + keywords.first(2).map(&:to_sym)
						when :pentacles
							[:material, :practical, :obtaining] + keywords.first(2).map(&:to_sym)
						when :swords
							[:thought, :conflict, :analysis] + keywords.first(2).map(&:to_sym)
						else
							keywords.first(5).map(&:to_sym)
						end
					end

					def build_elements_from_suggestions(suggestions)
						{
							motivations: suggestions.take(2),
							methodologies: suggestions[2..3] || [],
							evaluations: suggestions[4..5] || [],
							purposes: suggestions[6..7] || []
						}
					end

					def enrich_card(card, allow_reversed = true)
						return nil unless card
						enriched = card.dup
						enriched[:reversed] = allow_reversed && rand(2) == 0
						enriched[:upright_meanings] = card[:upright]
						enriched[:reversed_meanings] = card[:reversed]
						enriched
					end

					def find_card(name)
						@data.find_by_name(name)
					end
				end
			end
		end
	end
end
