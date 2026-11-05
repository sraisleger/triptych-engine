module WritersRoom
	class StreamingSceneDirector < SceneDirector
		# Extends SceneDirector with real-time streaming capabilities
		
		def initialize(scene, director_model: nil, subtext_engine: nil)
			super(scene, director_model: director_model, subtext_engine: subtext_engine)
			@streaming = true
		end

		def execute
			return false unless validate_scene

			begin
				scene.update!(status: 'running', started_at: Time.current)
				broadcast_status('started', { scene_name: scene.name })

				# Track character dialog for evolution
				@character_dialog = Hash.new { |h, k| h[k] = [] }

				# Activate Subtext if provided
				if @subtext_engine&.activate!
					@subtext_engine.start_scene!(scene)
					Rails.logger.info("Subtext behavioral simulation active for scene #{scene.name}")
				end

				# Generate opening context
				add_stage_direction("Scene: #{scene.name}")
				add_stage_direction("Setup: #{scene.setup}") if scene.setup.present?
				add_stage_direction("---")

				# Run the conversation with streaming
				run_conversation_with_streaming

				# Sync Subtext state back to WR models
				if @subtext_engine&.active?
					@subtext_engine.end_scene!(scene)
				end

				# Process character experiences and evolution
				process_character_evolution

				# Mark as complete
				scene.update!(
					status: 'completed',
					completed_at: Time.current,
					transcript: format_transcript,
					cost: @total_cost,
					llm_calls: @llm_call_count
				)

				broadcast_status('completed', {
					transcript: format_transcript,
					cost: @total_cost,
					llm_calls: @llm_call_count,
					duration: scene.duration
				})

				true
			rescue => e
				handle_error(e)
				false
			end
		end

		private

		def run_conversation_with_streaming
			characters = scene.characters.to_a
			conversation_history = build_initial_context
			exchange_count = 0

			while exchange_count < @max_turns
				# Check if scene was paused
				scene.reload
				if scene.status == 'paused'
					broadcast_status('paused')
					wait_for_resume
					broadcast_status('resumed')
				end

				break if scene.status == 'stopped'

				@turn_count = exchange_count + 1
				scene_state = build_scene_state(@turn_count)

				# Speaker selection — Subtext-driven if active, otherwise existing logic
				next_speaker = if @subtext_engine&.active?
					@subtext_engine.select_speaker(characters, scene_state)
				else
					determine_next_speaker(characters, conversation_history)
				end
				break unless next_speaker

				# Broadcast that this character is about to speak
				broadcast_character_typing(next_speaker)

				# Generate dialog with streaming
				dialog = generate_dialog_with_streaming(next_speaker, conversation_history)
				break if dialog.nil? || dialog.strip.empty?

				# Track for character evolution
				@character_dialog[next_speaker.id] << dialog

				# Add to transcript
				add_dialog(next_speaker.name, dialog, character_id: next_speaker.id)

				# Broadcast the complete dialog
				broadcast_dialog(next_speaker, dialog, exchange_count + 1)

				# Add to conversation history
				conversation_history << {
					role: 'assistant',
					content: "#{next_speaker.name}: #{dialog}",
					name: next_speaker.name.parameterize
				}

				# Subtext post-turn processing
				if @subtext_engine&.active?
					events = @subtext_engine.check_narrative_events(next_speaker, dialog, scene_state)
					events.each { |e| broadcast_narrative_event(e) }

					@subtext_engine.update_state_from_dialog!(next_speaker, dialog, scene_state)
					@subtext_engine.apply_collective_effects!(scene)

					break if @subtext_engine.scene_should_end?(scene, @turn_count)
				end

				exchange_count += 1

				# Advance scene phase at appropriate turn thresholds
				maybe_advance_phase(@turn_count, @max_turns)

				# Check if scene should end
				break if should_end_scene?(dialog, exchange_count)
			end

			add_stage_direction("---")
			add_stage_direction("Scene completed at #{Time.current.strftime('%Y-%m-%d %H:%M:%S')}")
			add_stage_direction("Total exchanges: #{exchange_count}")
		end

		def generate_dialog_with_streaming(character, conversation_history)
			model = character.configured_model
			system_prompt = build_enhanced_system_prompt(character)
			user_prompt = build_character_prompt(character, conversation_history)

			# Enhance prompt with Subtext behavioral context if active
			if @subtext_engine&.active?
				scene_state = build_scene_state(@turn_count)
				system_prompt = @subtext_engine.enhance_prompt(character, system_prompt, scene_state)
			end

			accumulated_text = ""

			begin
				# Use RubyLLM streaming
				RubyLLM.chat(model: model).stream(
					system: system_prompt,
					user: user_prompt,
					temperature: 0.8
				) do |chunk|
					if chunk.respond_to?(:content) && chunk.content.present?
						accumulated_text += chunk.content
						
						# Broadcast each chunk as it arrives
						broadcast_dialog_chunk(character, chunk.content)
					end
				end

				@llm_call_count += 1
				accumulated_text.strip

			rescue => e
				Rails.logger.error("Error streaming dialog for #{character.name}: #{e.message}")
				@errors << "Dialog generation failed for #{character.name}: #{e.message}"

				# Fallback to non-streaming
				broadcast_error("Streaming failed, falling back to standard generation")
				super(character, conversation_history)
			end
		end

		PAUSE_TIMEOUT_SECONDS = 1800 # 30 minutes max pause

		def wait_for_resume
			started_at = Time.current
			loop do
				sleep 1
				scene.reload
				break if scene.status != 'paused'
				break if Time.current - started_at > PAUSE_TIMEOUT_SECONDS
			end
		end

		# Broadcasting methods

		def broadcast_status(status, data = {})
			SceneExecutionChannel.broadcast_to(
				scene,
				{
					type: 'status',
					status: status,
					timestamp: Time.current.iso8601,
					data: data
				}
			)
		end

		def broadcast_character_typing(character)
			SceneExecutionChannel.broadcast_to(
				scene,
				{
					type: 'typing',
					character_id: character.id,
					character_name: character.name,
					timestamp: Time.current.iso8601
				}
			)
		end

		def broadcast_dialog_chunk(character, chunk)
			SceneExecutionChannel.broadcast_to(
				scene,
				{
					type: 'dialog_chunk',
					character_id: character.id,
					character_name: character.name,
					chunk: chunk,
					timestamp: Time.current.iso8601
				}
			)
		end

		def broadcast_dialog(character, dialog, turn_number)
			SceneExecutionChannel.broadcast_to(
				scene,
				{
					type: 'dialog_complete',
					character_id: character.id,
					character_name: character.name,
					dialog: dialog,
					turn: turn_number,
					timestamp: Time.current.iso8601
				}
			)
		end

		def broadcast_error(message)
			SceneExecutionChannel.broadcast_to(
				scene,
				{
					type: 'error',
					message: message,
					timestamp: Time.current.iso8601
				}
			)
		end

		def handle_error(error)
			super(error)
			broadcast_status('failed', { error: error.message })
		end
	end
end
