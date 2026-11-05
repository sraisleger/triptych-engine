module WritersRoom
	class Memory
		class MetaMemory < Memory
			# Actor knowledge (4th wall information)
			# Example: "This is a TV show, play to the camera"
			# Example: "The audience knows the killer's identity"
			
			def accessible_to_character?
				false  # Character cannot access meta knowledge
			end
			
			# Meta memories don't decay
			def current_clarity
				1.0
			end
		end
	end
end
