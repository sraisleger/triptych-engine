#!/usr/bin/env ruby

require_relative '../../dramatica'

puts "=" * 80
puts "DRAMATICA NARRATIVE ENGINE - DEMONSTRATION"
puts "=" * 80
puts

puts "Engine Info:"
puts "-" * 80
info = WritersRoom::Engines::Dramatica.info
puts "Name: #{info[:name]}"
puts "Version: #{info[:version]}"
puts "Description: #{info[:description]}"
puts
puts "Structure:"
info[:structure].each do |key, value|
	puts "  #{key}: #{value}"
end
puts
puts "Features:"
info[:features].each do |feature|
	puts "  - #{feature}"
end
puts
puts "=" * 80
puts

engine = WritersRoom::Engines::Dramatica.create_engine

puts "EXAMPLE 1: Random Story Generation"
puts "-" * 80
random_result = engine.generate(mode: :random)
puts random_result[:storyform].summary
puts

puts "=" * 80
puts "EXAMPLE 2: Noir Tragedy (Expert Mode)"
puts "-" * 80

noir_dynamics = {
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

noir_result = engine.generate(
	mode: :expert,
	dynamics: noir_dynamics
)

puts noir_result[:storyform].summary
puts

puts "=" * 80
puts "EXAMPLE 3: Illustration"
puts "-" * 80

context = {
	genre: 'noir',
	setting: '1940s Los Angeles',
	tone: 'cynical',
	style: 'hardboiled'
}

illustrated = engine.illustrate(noir_result[:storyform], context)

puts "Characters:"
illustrated[:characters].each do |char|
	puts "  - #{char[:name]} (#{char[:archetype] || 'complex'})"
	puts "    #{char[:description]}"
end
puts

puts "Scenes Generated: #{illustrated[:scenes].size}"
puts "Thematic Statement: #{illustrated[:thematic_statement]}"
puts

puts "=" * 80
puts "EXAMPLE 4: Cross-System Integration"
puts "-" * 80

puts "\nTarot to Dramatica Translation:"
[ :cups, :wands, :pentacles, :swords ].each do |suit|
	result = engine.translate(:tarot, :dramatica, suit)
	puts "  #{suit} -> #{result[:translated]} (#{result[:explanation]})"
end

puts "\nI Ching Consultation:"
i_ching_result = engine.apply_i_ching(noir_result[:storyform], "What should happen in Act 2?")
puts "  Hexagram: #{i_ching_result[:hexagram]} - #{i_ching_result[:hexagram_name]}"
puts "  Judgment: #{i_ching_result[:judgment]}"
puts "  Narrative Interpretation:"
puts "    Domain: #{i_ching_result[:narrative_interpretation][:domain]}"
puts "    Wisdom: #{i_ching_result[:narrative_interpretation][:wisdom]}"
puts

puts "=" * 80
puts "EXAMPLE 5: System Explanation"
puts "-" * 80
puts engine.explain_system
puts

puts "=" * 80
puts "DEMONSTRATION COMPLETE"
puts "=" * 80
