module Subtext
	module Representations
		class Narrative < Base
			include Subtext::Representations::Contracts::Communicable

			def initialize(source_agent, context = {})
				super
				@character_name = context[:character_name] || source_agent.id
				@narrative_role = context[:role] || :protagonist
				@emotional_intensity = 1.0
				@voice_modulation = {}
			end

			def speak(content, style: :default)
				character_voice = apply_character_voice(content, style)
				{
					type: :dialogue,
					character: @character_name,
					content: character_voice,
					emotional_state: current_emotional_state,
					style: style
				}
			end

			def listen(message)
				{
					type: :listening,
					character: @character_name,
					message: message,
					understanding: analyze_understanding(message)
				}
			end

			def understand?(concept)
				!concept.to_s.empty?
			end

			def act(action)
				{
					type: :action,
					character: @character_name,
					action: narrativize_action(action),
					consequences: predict_narrative_consequences(action),
					intensity: @emotional_intensity
				}
			end

			def think(thought)
				{
					type: :internal_monologue,
					character: @character_name,
					thought: apply_character_perspective(thought),
					visibility: :narrator_only,
					depth: context_value(:introspection_depth, :normal)
				}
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

			def apply_character_voice(content, _style)
				voice = content.dup

				voice = modulate_for_emotion(voice, @voice_modulation[:emotion]) if @voice_modulation[:emotion]
				voice = add_urgency(voice, @voice_modulation[:urgency]) if @voice_modulation[:urgency]

				voice
			end

			def modulate_for_emotion(text, emotion)
				case emotion
				when :stressed then "#{text}!"
				when :calm     then text.downcase
				when :excited  then text.upcase
				else text
				end
			end

			def add_urgency(text, level)
				case level
				when :high, :extreme then "#{text}!!"
				else text
				end
			end

			def current_emotional_state
				{ intensity: @emotional_intensity, modulation: @voice_modulation }
			end

			def narrativize_action(action)
				"#{@character_name} #{action}"
			end

			def predict_narrative_consequences(action)
				["consequence of #{action}"]
			end

			def apply_character_perspective(thought)
				"#{@character_name} thinks: #{thought}"
			end

			def analyze_understanding(message)
				message.to_s.split.size > 3 ? :full : :partial
			end
		end
	end
end
