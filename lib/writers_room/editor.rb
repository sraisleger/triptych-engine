require "debug_me"

module WritersRoom
	# Editor - Post-production script refinement and quality control
	#
	# The Editor reviews completed scene transcripts and applies editorial
	# improvements based on SKILL.md guidelines and character personality cards.
	#
	# Responsibilities:
	# - Review scene transcripts for consistency and quality
	# - Apply SKILL.md editorial guidelines
	# - Ensure character voices match personality cards
	# - Fix dialog pacing and flow issues
	# - Maintain narrative consistency across scenes
	# - Suggest or apply revisions to improve readability
	# - Generate editorial notes and suggestions
	#
	# The Editor uses Claude 3.5 Haiku for fast, cost-effective editing
	# with access to the full SKILL.md document for guidance.

	class Editor
		include LLMKit
		source_models_from :openrouter
		# Editor always uses Claude Haiku for cost-effective editing
		primary_llm :haiku

		attr_reader :project, :skill_doc, :personality_cards

		def initialize(project:, skill_doc: nil, personality_cards: {})
			@project = project
			@skill_doc = skill_doc || load_skill_doc
			@personality_cards = personality_cards
			@model = resolve_llm(:primary)
		end

		# Edit a completed scene transcript
		def edit_scene(scene, transcript)
			system_prompt = build_system_prompt(scene)
			user_prompt = build_edit_prompt(scene, transcript)

			response = RubyLLM.chat(model: @model).ask(
				system: system_prompt,
				user: user_prompt
			)

			{
				original: transcript,
				edited: response.content,
				notes: extract_editorial_notes(response),
				model: @model
			}
		end

		# Review transcript for issues without editing
		def review_scene(scene, transcript)
			system_prompt = build_system_prompt(scene)

			user_prompt = <<~PROMPT
				Review this scene transcript and provide editorial feedback:

				Scene: #{scene.name}
				Characters: #{scene.characters.map(&:name).join(', ')}

				Transcript:
				#{transcript}

				Provide:
				1. Overall quality assessment
				2. Character voice consistency issues
				3. Pacing and flow problems
				4. Suggestions for improvement
				5. Specific lines that need revision
			PROMPT

			response = RubyLLM.chat(model: @model).ask(
				system: system_prompt,
				user: user_prompt
			)

			{
				review: response.content,
				model: @model
			}
		end

		# Generate editorial notes for a scene
		def generate_notes(scene, transcript)
			notes = {
				scene_id: scene.id,
				scene_title: scene.name,
				character_count: scene.characters.count,
				transcript_length: transcript.length,
				issues: [],
				suggestions: []
			}

			# Analyze for common issues
			notes[:issues] << "Transcript too short" if transcript.length < 500
			notes[:issues] << "Transcript too long" if transcript.length > 5000

			# Check character balance
			character_lines = count_character_lines(transcript, scene.characters)
			imbalanced = character_lines.select { |_, count| count < 2 }
			if imbalanced.any?
				notes[:issues] << "Characters with few lines: #{imbalanced.keys.join(', ')}"
			end

			notes
		end

		private

		def build_system_prompt(scene)
			prompt = <<~SYSTEM
				You are an experienced script editor working on a scene for "#{@project.name}".

				Your role is to refine dialog while maintaining:
				- Character voice consistency
				- Natural conversation flow
				- Scene pacing and rhythm
				- Narrative coherence

			SYSTEM

			# Add SKILL.md guidelines if available
			if @skill_doc.present?
				prompt += "\nEditorial Guidelines:\n#{@skill_doc}\n"
			end

			# Add personality cards for characters in scene
			if @personality_cards.any?
				prompt += "\nCharacter Personality Cards:\n"
				scene.characters.each do |char|
					if @personality_cards[char.name]
						prompt += "\n#{char.name}:\n#{@personality_cards[char.name]}\n"
					end
				end
			end

			prompt
		end

		def build_edit_prompt(scene, transcript)
			<<~PROMPT
				Edit this scene transcript to improve quality while maintaining character voices:

				Scene: #{scene.name}
				#{scene.description if scene.description.present?}

				Characters:
				#{scene.characters.map { |c| "- #{c.name}: #{c.description}" }.join("\n")}

				Original Transcript:
				#{transcript}

				Please:
				1. Improve dialog flow and pacing
				2. Ensure character voices are distinct and consistent
				3. Fix any awkward phrasing
				4. Maintain the scene's intent and emotional beats
				5. Keep edits minimal - preserve what works

				Provide the edited transcript followed by brief editorial notes.
			PROMPT
		end

		def extract_editorial_notes(response)
			# Extract notes section if present
			content = response.content
			if content.include?("Editorial Notes:") || content.include?("Notes:")
				notes_section = content.split(/Editorial Notes:|Notes:/).last
				notes_section.strip
			else
				"No specific notes provided"
			end
		end

		def count_character_lines(transcript, characters)
			counts = {}
			characters.each { |c| counts[c.name] = 0 }

			# Simple line counting - looks for "CHARACTER:" patterns
			transcript.lines.each do |line|
				characters.each do |char|
					counts[char.name] += 1 if line.start_with?("#{char.name}:")
				end
			end

			counts
		end

		def load_skill_doc
			skill_path = WritersRoom::Engine.root.join('skills', 'editor', 'SKILL.md')
			File.exist?(skill_path) ? File.read(skill_path) : nil
		end
	end
end
