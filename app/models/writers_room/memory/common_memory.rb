module WritersRoom
	class Memory
		class CommonMemory < Memory
			# Cultural/educational knowledge shared across characters
			# Examples: "The sky is blue", "WWII was in the 1940s"
			# Can be negated for period pieces or isolated cultures
			
			# Scopes
			scope :active, -> { where(negates_common_knowledge: false) }
			scope :negated, -> { where(negates_common_knowledge: true) }
			
			# === CLASS METHODS ===
			
			def self.applicable_to_profile?(character_profile, time_period: nil, culture: nil)
				# Check if this common knowledge applies to character
				return false if negates_common_knowledge
				
				# Could add temporal/cultural constraints here
				# Example: Check if character's backstory allows this knowledge
				
				true
			end
			
			# === INSTANCE METHODS ===
			
			# Common memories don't decay (they're cultural constants)
			def current_clarity
				negates_common_knowledge ? 0.0 : 1.0
			end
			
			# Common memories don't belong to specific characters
			# They're shared unless explicitly negated
			def shared_knowledge?
				!negates_common_knowledge
			end
		end
	end
end
