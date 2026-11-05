module WritersRoom
	module Engines
		module Dramatica
			module Integration
				class IChingBridge
					attr_reader :variations_by_number

					def initialize
						@variations_by_number = build_variation_mapping
						@data = WritersRoom::Engines::Divination::IChingData
					end

					def apply_i_ching_to_character_arc(main_character, hexagram_cast)
						primary = hexagram_data(hexagram_cast[:primary])
						primary_elements = hexagram_to_elements(primary)

						growth_points = (hexagram_cast[:changing_lines] || []).map do |line_num|
							{
								act_number: (line_num / 1.5).ceil,
								line_position: line_num,
								line_meaning: @data.line_meaning(line_num),
								element_to_change: primary_elements[line_num - 1],
								transforms_to: get_transformed_element(
									primary_elements[line_num - 1],
									hexagram_cast[:transformed]
								),
								philosophical_weight: calculate_philosophical_weight(line_num)
							}
						end

						main_character.metadata ||= {}
						main_character.metadata[:i_ching] = {
							primary_hexagram: primary[:seq],
							primary_name: primary[:name],
							primary_signature: primary[:signature],
							trigram_above: @data.above_trigram(primary)[:name],
							trigram_below: @data.below_trigram(primary)[:name],
							transformed_hexagram: hexagram_cast[:transformed],
							growth_points: growth_points,
							transformation_intensity: (hexagram_cast[:changing_lines] || []).length
						}

						main_character
					end

					def map_hexagram_to_variation(hexagram_number)
						@variations_by_number[hexagram_number]
					end

					def consult_i_ching_for_story(storyform, question)
						cast = simulate_hexagram_cast
						primary = cast[:primary]
						transformed = cast[:transformed]

						{
							question: question,
							hexagram: primary[:seq],
							hexagram_name: primary[:name],
							hexagram_signature: primary[:signature],
							trigram_above: @data.above_trigram(primary)[:name],
							trigram_below: @data.below_trigram(primary)[:name],
							judgment: hexagram_judgment(primary),
							image: hexagram_image(primary),
							changing_lines: (cast[:changing_lines] || []).map do |line|
								{
									line: line,
									meaning: @data.line_meaning(line),
									text: line_text(primary, line),
									application_to_story: apply_to_storyform(storyform, primary, line)
								}
							end,
							transformed_hexagram: transformed ? transformed[:seq] : nil,
							transformed_name: transformed ? transformed[:name] : nil,
							narrative_interpretation: interpret_for_narrative(cast, storyform)
						}
					end

					private

					def build_variation_mapping
						mapping = {}
						(1..64).each do |i|
							mapping[i] = {
								number: i,
								name: "Variation #{i}",
								domain: [:universe, :physics, :mind, :psychology][i % 4],
								type: "Type #{(i / 4) + 1}"
							}
						end
						mapping
					end

					def hexagram_to_elements(hexagram)
						sig = hexagram.is_a?(Hash) ? hexagram[:signature] : hexagram_data(hexagram)[:signature]
						trigrams = [@data.below_trigram(hexagram), @data.above_trigram(hexagram)]
						base_elements = sig.chars.map.with_index do |line, idx|
							trigram_idx = idx < 3 ? 0 : 1
							line_pos = idx < 3 ? idx : idx - 3
							"#{trigrams[trigram_idx][:name]}_#{line == '1' ? 'yang' : 'yin'}_line#{line_pos + 1}"
						end
						base_elements
					end

					def get_transformed_element(original_element, transformed_hexagram)
						transformed_data = hexagram_data(transformed_hexagram)
						"#{original_element} → #{transformed_data[:name]}"
					end

					def hexagram_data(ref)
						return ref if ref.is_a?(Hash)
						return @data.find_by_seq(ref) if ref.is_a?(Integer)
						@data.find_by_signature(ref.to_s)
					end

					def calculate_philosophical_weight(line_number)
						case line_number
						when 1
							0.5
						when 2, 3
							0.75
						when 4, 5
							1.0
						when 6
							1.25
						else
							0.5
						end
					end

					def simulate_hexagram_cast
						cast = @data.cast
						{
							primary: cast[:primary],
							changing_lines: cast[:changing_lines],
							transformed: cast[:transformed]
						}
					end

					def hexagram_name(hexagram)
						data = hexagram_data(hexagram)
						data ? data[:name] : 'Unknown'
					end

					def hexagram_judgment(hexagram)
						data = hexagram_data(hexagram)
						above = @data.above_trigram(data)
						below = @data.below_trigram(data)
						"#{data[:name]} (#{above[:name]} above #{below[:name]}): " \
						"The judgment speaks to the movement from #{below[:attribute]} to #{above[:attribute]}. " \
						"#{above[:element]} and #{below[:element]} interact to create the conditions for #{data[:name].downcase}."
					end

					def hexagram_image(hexagram)
						data = hexagram_data(hexagram)
						above = @data.above_trigram(data)
						below = @data.below_trigram(data)
						"The image: #{above[:name]} above, #{below[:name]} below. " \
						"#{above[:attribute]} energy moves through #{below[:attribute]} receptivity. " \
						"Direction flows from #{below[:direction]} toward #{above[:direction]}."
					end

					def line_text(hexagram, line)
						data = hexagram_data(hexagram)
						meaning = @data.line_meaning(line)
						"Line #{line} of #{data[:name]}: #{meaning}. " \
						"When this line changes, the situation transforms toward #{data[:name]}'s complement."
					end

					def apply_to_storyform(storyform, hexagram, line)
						act = (line / 1.5).ceil
						meaning = @data.line_meaning(line)
						"In Act #{act}, the story confronts its #{meaning}. " \
						"This is where the narrative must process the energy of this changing line."
					end

					def interpret_for_narrative(cast, storyform)
						primary = cast[:primary]
						primary_seq = primary.is_a?(Hash) ? primary[:seq] : primary
						variation = map_hexagram_to_variation(primary_seq)
						is_active = variation_active?(variation, storyform)

						wisdom = generate_wisdom(cast, variation)
						guidance = generate_story_guidance(cast, variation, storyform)

						{
							hexagram_name: hexagram_name(primary),
							hexagram_seq: primary_seq,
							variation_name: variation[:name],
							domain: variation[:domain],
							connection: is_active ? :active_in_story : :potential_theme,
							wisdom: wisdom,
							story_guidance: guidance
						}
					end

					def variation_active?(variation, storyform)
						storyform.throughlines.values.any? do |throughline|
							throughline.domain == variation[:domain]
						end
					end

					def generate_wisdom(cast, variation)
						primary = cast[:primary]
						primary_name = hexagram_name(primary)
						transformation_note = if (cast[:changing_lines] || []).length > 0
							"With #{cast[:changing_lines].length} changing lines, expect significant transformation. " \
							"The situation moves from #{primary_name} toward #{hexagram_name(cast[:transformed])}."
						else
							'No changing lines indicate stability in this dimension.'
						end

						"In the matter of #{variation[:name]}, #{primary_name} counsels wisdom. #{transformation_note}"
					end

					def generate_story_guidance(cast, variation, storyform)
						primary = cast[:primary]
						primary_name = hexagram_name(primary)
						"Consider how #{variation[:domain]} domain themes interact with #{primary_name} (hexagram #{primary.is_a?(Hash) ? primary[:seq] : primary}). " \
						"The #{variation[:name]} variation offers a path through this narrative territory."
					end
				end
			end
		end
	end
end
