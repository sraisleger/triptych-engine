# CharacterNarrativeRepresentation — Rep representation for WritersRoom characters
# Maps CharacterProfile psychological state to Rep context modifiers

module WritersRoom
	module Representations
		class CharacterNarrativeRepresentation < Subtext::Representations::Base
			def initialize(source_character, context = {})
				super
				@character_name = context[:character_name] || source_character.name
				@archetype = context[:archetype] || source_character.archetype
				@voice_style = context[:voice_style] || source_character.voice_style
				@emotional_intensity = 1.0
				@voice_modulation = {}
				apply_psychological_state if source_character.respond_to?(:profile) && source_character.profile
			end

			def speak(content, style: :default)
				{
					type: :dialogue,
					character: @character_name,
					content: apply_voice(content),
					emotional_state: current_emotional_state,
					style: style,
					archetype: @archetype
				}
			end

			def think(thought)
				{
					type: :internal_monologue,
					character: @character_name,
					thought: thought,
					archetype: @archetype,
					depth: context_value(:introspection_depth, :normal)
				}
			end

			def act(action)
				{
					type: :action,
					character: @character_name,
					action: action,
					intensity: @emotional_intensity
				}
			end

			def to_prompt_section
				parts = []
				parts << "Character: #{@character_name}"
				parts << "Archetype: #{@archetype}" if @archetype
				parts << "Voice: #{@voice_style}" if @voice_style

				if @voice_modulation.any?
					parts << "Emotional context:"
					@voice_modulation.each { |k, v| parts << "- #{k}: #{v}" }
				end

				parts.join("\n")
			end

			protected

			def apply_deadline_pressure(modifier)
				@emotional_intensity *= (1.0 + modifier.intensity_value)
				@voice_modulation[:urgency] = modifier.intensity
			end

			def apply_emotional_state(modifier)
				@emotional_intensity = modifier.intensity_value
				@voice_modulation[:emotion] = modifier.options[:emotion]
			end

			private

			def apply_psychological_state
				profile = source.profile
				state = profile.psychological_state || {}

				cynicism = state['cynicism'].to_f
				anxiety = state['anxiety'].to_f
				hope = state['hope'].to_f
				trust = state['trust'].to_f

				if cynicism > 7.0
					@voice_modulation[:cynicism] = :high
				elsif cynicism > 5.0
					@voice_modulation[:cynicism] = :moderate
				end

				if anxiety > 7.0
					@emotional_intensity = 1.5
					@voice_modulation[:anxiety] = :high
				elsif anxiety > 5.0
					@voice_modulation[:anxiety] = :moderate
				end

				if hope < 3.0
					@voice_modulation[:despair] = :high
				elsif hope > 7.0
					@voice_modulation[:optimism] = :high
				end

				if trust < 3.0
					@voice_modulation[:distrust] = :high
				end
			end

			def apply_voice(content)
				voice = content.dup
				voice = "#{voice}!" if @voice_modulation[:urgency] == :high
				voice
			end

			def current_emotional_state
				{
					intensity: @emotional_intensity,
					modulation: @voice_modulation
				}
			end
		end
	end
end
