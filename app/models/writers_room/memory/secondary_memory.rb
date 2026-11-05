module WritersRoom
	class Memory
		class SecondaryMemory < Memory
			# Hearsay - information learned from others
			# Twice removed from source (or more)
			
			belongs_to :informant, class_name: 'Character', foreign_key: :source_id, optional: true
			
			# Callbacks
			before_create :apply_hearsay_penalty
			
			# === INSTANCE METHODS ===
			
			# Secondary memories are inherently less reliable
			def reliability
				clarity * 0.7  # Max 70% reliable
			end
			
			private
			
			def apply_hearsay_penalty
				# Secondary memories start with reduced clarity
				self.clarity = (clarity || 1.0) * 0.7
				
				# Faster decay rate
				self.base_decay_rate = (base_decay_rate || 0.01) * 1.5
			end
		end
	end
end
