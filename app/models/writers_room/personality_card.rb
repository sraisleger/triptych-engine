module WritersRoom
	class PersonalityCard < ApplicationRecord
		# belongs_to :account removed (LFB-351) — host has no Account model;
		# account_id column is an inert soft reference.
		has_many :character_profiles, class_name: 'WritersRoom::CharacterProfile'
		has_many :characters, through: :character_profiles
		
		validates :name, presence: true
		
		# Scopes
		scope :templates, -> { where(template: true) }
		scope :custom, -> { where(template: false) }
		scope :by_archetype, ->(archetype) { where(archetype: archetype) if archetype.present? }
		
		# JSON field accessors with defaults
		attribute :voice_profile, :json, default: {}
		attribute :speech_patterns, :json, default: []
		attribute :example_dialog, :json, default: []
		attribute :personality_traits, :json, default: {}
		attribute :consistency_rules, :json, default: {}
		attribute :background_influences, :json, default: []
		attribute :quirks, :json, default: []
		
		# Clone template to create unique instance for character
		def instantiate_for_character(character)
			clone = self.dup
			clone.template = false
			clone.account_id = nil # no Account model in host (LFB-351)
			clone.name = "#{name} (#{character.name})"
			clone.save!
			clone
		end
		
		# Get example dialog for a situation
		def examples_for(situation_keyword)
			return [] unless example_dialog.present?
			
			example_dialog.select do |ex|
				ex['situation']&.downcase&.include?(situation_keyword.downcase)
			end
		end
		
		# Add new example from actual scene
		def learn_from_scene(situation, line, context = nil)
			new_example = {
				'situation' => situation,
				'line' => line,
				'context' => context,
				'learned_at' => Time.current.iso8601
			}
			
			self.example_dialog = (example_dialog || []) + [new_example]
			save
		end
		
		# Get signature phrases as array
		def signature_phrases
			voice_profile.dig('signature_phrases') || []
		end
		
		# Check if dialog follows consistency rules
		def check_consistency(dialog_line)
			issues = []
			return issues unless consistency_rules.present?
			
			# Check avoid patterns
			if consistency_rules['avoid']
				consistency_rules['avoid'].each do |avoid_pattern|
					# Simple keyword check (can be enhanced with regex)
					if dialog_line.downcase.include?(avoid_pattern.downcase)
						issues << "Uses avoided pattern: #{avoid_pattern}"
					end
				end
			end
			
			issues
		end
		
		# Generate LLM prompt section for this personality card
		def to_prompt
			parts = []
			
			# Voice profile
			if voice_profile.present?
				parts << "Voice & Style:"
				parts << "- Tone: #{voice_profile['tone']}" if voice_profile['tone']
				parts << "- Vocabulary: #{voice_profile['vocabulary_level']}" if voice_profile['vocabulary_level']
				parts << "- Pace: #{voice_profile['speech_pace']}" if voice_profile['speech_pace']
				
				if signature_phrases.any?
					parts << "\nSignature phrases:"
					signature_phrases.take(5).each { |phrase| parts << "- \"#{phrase}\"" }
				end
			end
			
			# Speech patterns
			if speech_patterns.present? && speech_patterns.any?
				parts << "\nSpeech patterns:"
				speech_patterns.take(5).each { |pattern| parts << "- #{pattern}" }
			end
			
			# Example dialog
			if example_dialog.present? && example_dialog.any?
				parts << "\nExample dialog:"
				example_dialog.take(3).each do |ex|
					parts << "[#{ex['situation']}]: \"#{ex['line']}\""
				end
			end
			
			# Consistency rules
			if consistency_rules.present?
				if consistency_rules['maintain']&.any?
					parts << "\nAlways maintain:"
					consistency_rules['maintain'].take(3).each { |rule| parts << "- #{rule}" }
				end
				
				if consistency_rules['avoid']&.any?
					parts << "\nAvoid:"
					consistency_rules['avoid'].take(3).each { |rule| parts << "- #{rule}" }
				end
			end
			
			parts.join("\n")
		end
	end
end
