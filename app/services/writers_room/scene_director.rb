module WritersRoom
  class SceneDirector
    include LLMKit

    # Director uses Claude Sonnet or Gemini Flash for orchestration
    primary_llm :sonnet  # Claude 3.5 Sonnet for complex scenes
    fallback_llm :gemini_flash  # Gemini Flash for faster execution
    source_models_from :openrouter

    attr_reader :scene, :transcript, :errors, :director_model, :subtext_engine

    def initialize(scene, director_model: nil, subtext_engine: nil)
      @scene = scene
      @transcript = []
      @errors = []
      @turn_count = 0
      @max_turns = 15 # Target: 10-20 exchanges total
      @director_model = director_model || resolve_llm(:primary)
      @subtext_engine = subtext_engine
      @skill_doc = load_skill_doc
      @total_cost = 0.0
      @llm_call_count = 0
    end

    def execute
      return false unless validate_scene

      begin
        scene.update!(status: 'running', started_at: Time.current)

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

        # Run the conversation
        run_conversation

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

        true
      rescue => e
        handle_error(e)
        false
      end
    end

    private

    def validate_scene
      if scene.characters.count < 2
        @errors << "Scene must have at least 2 characters"
        return false
      end

      if scene.characters.any? { |c| c.system_prompt.blank? }
        @errors << "All characters must have a system prompt configured"
        return false
      end

      true
    end

    def run_conversation
      characters = scene.characters.to_a
      conversation_history = build_initial_context
      exchange_count = 0
      max_turns = scene.respond_to?(:max_turns) ? (scene.max_turns || @max_turns) : @max_turns

      # Director orchestrates the scene
      while exchange_count < max_turns
        @turn_count = exchange_count + 1
        scene_state = build_scene_state(@turn_count)

        # Speaker selection — Subtext-driven if active, otherwise existing logic
        next_speaker = if @subtext_engine&.active?
          @subtext_engine.select_speaker(characters, scene_state)
        else
          determine_next_speaker(characters, conversation_history)
        end
        break unless next_speaker

        # Generate dialog for this character with director guidance
        dialog = generate_dialog(next_speaker, conversation_history)
        break if dialog.nil? || dialog.strip.empty?

        # Track for character evolution
        @character_dialog[next_speaker.id] << dialog

        # Add to transcript
        add_dialog(next_speaker.name, dialog, character_id: next_speaker.id)

        # Add to conversation history for context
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
        maybe_advance_phase(@turn_count, max_turns)

        # Check if scene should end naturally
        break if should_end_scene?(dialog, exchange_count)
      end

      add_stage_direction("---")
      add_stage_direction("Scene completed at #{Time.current.strftime('%Y-%m-%d %H:%M:%S')}")
      add_stage_direction("Total exchanges: #{exchange_count}")
    end

    def build_scene_state(turn)
      {
        scene_id: scene.id,
        scene_name: scene.name,
        phase: scene.respond_to?(:current_phase) ? scene.current_phase : 'opening',
        turn: turn,
        dialog_history: dialog_history_array,
        project_id: scene.project_id
      }
    end

    def dialog_history_array
      @transcript.select { |t| t[:type] == 'dialog' }.map do |t|
        { speaker: t[:character], speaker_id: t[:character_id], text: t[:text] }
      end
    end

    def maybe_advance_phase(turn, max_turns)
      return unless @subtext_engine&.active?
      return unless scene.respond_to?(:advance_phase!)
      progress = turn.to_f / max_turns
      phases = Scene::SCENE_PHASES
      target_idx = (progress * phases.size).to_i.clamp(0, phases.size - 1)
      current_idx = phases.index(scene.current_phase) || 0
      if target_idx > current_idx
        old_phase = scene.current_phase
        new_phase = scene.advance_phase!
        @subtext_engine.advance_phase!(scene)

        variation = resolve_triptych_variation(new_phase)
        SceneExecutionChannel.broadcast_phase_change(scene, new_phase, variation)
      end
    end

    def resolve_triptych_variation(phase)
      return nil unless defined?(WritersRoom::Engines::Triptych)
      manifest_path = Rails.root.join('.prj', 'triptych-player', 'manifest.json')
      return nil unless File.exist?(manifest_path)
      resolver = WritersRoom::Engines::Triptych::VariationResolver.new(
        WritersRoom::Engines::Triptych::ManifestParser.new(manifest_path.to_s)
      )
      vid = resolver.resolve_variation_for_phase(phase)
      resolver.variation_switch_message(phase, vid)
    rescue => e
      Rails.logger.warn("Triptych variation resolution failed: #{e.message}")
      nil
    end

    def broadcast_narrative_event(event)
      SceneExecutionChannel.broadcast_to(
        scene,
        type: 'narrative_event',
        event: event
      )
    rescue => e
      Rails.logger.warn("Failed to broadcast narrative event: #{e.message}")
    end

    def build_initial_context
      context = []

      # Add scene setup as system context
      if scene.setup.present?
        context << {
          role: 'system',
          content: "Scene context: #{scene.setup}"
        }
      end

      # Add project context if available
      if scene.project.description.present?
        context << {
          role: 'system',
          content: "Project: #{scene.project.description}"
        }
      end

      context
    end

    def generate_dialog(character, conversation_history)
      model = character.configured_model

      # Build character prompt with full scene context
      system_prompt = build_enhanced_system_prompt(character)
      user_prompt = build_character_prompt(character, conversation_history)

      # Enhance prompt with Subtext behavioral context if active
      if @subtext_engine&.active?
        scene_state = build_scene_state(@turn_count)
        system_prompt = @subtext_engine.enhance_prompt(character, system_prompt, scene_state)
      end

      # Use RubyLLM to generate dialog
      response = RubyLLM.chat(model: model).ask(
        system: system_prompt,
        user: user_prompt,
        temperature: 0.8  # More creative for character dialog
      )
      
      # Track cost and calls
      @llm_call_count += 1
      if response.respond_to?(:usage) && response.usage
        cost = estimate_cost(model, response.usage)
        @total_cost += cost
      end

      response.content.strip
    rescue => e
      Rails.logger.error("Error generating dialog for #{character.name}: #{e.message}")
      @errors << "Dialog generation failed for #{character.name}: #{e.message}"

      # Try fallback model
      if model != resolve_llm(:haiku)
        Rails.logger.info("Retrying with fallback model...")
        begin
          response = RubyLLM.chat(model: resolve_llm(:haiku)).ask(
            system: system_prompt,
            user: user_prompt
          )
          return response.content.strip
        rescue => fallback_error
          Rails.logger.error("Fallback also failed: #{fallback_error.message}")
        end
      end

      "[#{character.name} has no response]"
    end

    def build_enhanced_system_prompt(character)
      # Use character profile if available
      if character.profile && character.profile.personality_card
        # Profile includes personality card, psychological state, memories
        prompt = character.profile.to_system_prompt(
          include_memories: true,
          situation: scene.name
        )
      else
        # Fallback to basic prompt
        prompt = character.system_prompt || character.default_system_prompt
      end

      # Add scene context
      prompt += "\n\nCurrent Scene: #{scene.name}"
      prompt += "\nLocation: #{scene.location}" if scene.location.present?
      prompt += "\nSetup: #{scene.setup}" if scene.setup.present?

      # Add character archetype guidance if available
      if character.archetype.present?
        prompt += "\n\nYour role archetype: #{character.archetype}"
        prompt += "\n#{archetype_guidance(character.archetype)}"
      end

      # Add Rep narrative representation context if available
      begin
        rep = character.narrative_representation
        prompt += "\n\n#{rep.to_prompt_section}" if rep.respond_to?(:to_prompt_section)
      rescue => e
        # Representation not available — skip silently
      end

      prompt += "\n\nRemember: Stay in character. Keep responses natural and conversational (1-3 sentences)."
      prompt
    end

    def build_character_prompt(character, history)
      prompt_parts = []

      # Add recent dialog history (last 5 exchanges)
      recent_dialog = history.select { |h| h[:role] == 'assistant' }.last(5)
      if recent_dialog.any?
        prompt_parts << "Recent dialog:"
        recent_dialog.each { |d| prompt_parts << d[:content] }
        prompt_parts << ""
      end

      # Determine context and guidance
      last_speaker = history.last&.dig(:name)

      if last_speaker && last_speaker != character.name.parameterize
        prompt_parts << "#{last_speaker} just spoke. How do you (#{character.name}) respond?"
      elsif history.length < 3
        prompt_parts << "This is the beginning of the scene. As #{character.name}, speak first to set the tone."
      else
        prompt_parts << "As #{character.name}, advance the conversation naturally."
      end

      prompt_parts << "\nKeep your response conversational and in character (1-3 sentences)."

      prompt_parts.join("\n")
    end

    def determine_next_speaker(characters, history)
      return characters.first if history.empty? || history.none? { |h| h[:role] == 'assistant' }

      # Use AI-driven speaker selection for better dramatic pacing
      ai_select_speaker(characters, history)
    rescue => e
      Rails.logger.warn("AI speaker selection failed, falling back to round-robin: #{e.message}")
      fallback_select_speaker(characters, history)
    end

    def ai_select_speaker(characters, history)
      char_list = characters.map { |c| "- #{c.name} (#{c.archetype || 'character'})" }.join("\n")
      recent = history.select { |h| h[:role] == 'assistant' }.last(5).map { |h| h[:content] }.join("\n")

      prompt = <<~PROMPT
        You are directing a scene. Given the recent dialog and available characters, choose who should speak next.

        Characters available:
        #{char_list}

        Recent dialog:
        #{recent}

        Respond with ONLY the character name who should speak next. Consider dramatic pacing, who has unresolved tension, and who hasn't spoken recently.
      PROMPT

      director_system = "You are a scene director. Respond with only a character name."
      director_system += "\n\n#{@skill_doc}" if @skill_doc.present?

      response = RubyLLM.chat(model: @director_model).ask(
        system: director_system,
        user: prompt,
        temperature: 0.3
      )

      name = response.content.strip
      characters.find { |c| c.name.downcase == name.downcase } || fallback_select_speaker(characters, history)
    end

    def fallback_select_speaker(characters, history)
      last_entry = history.reverse.find { |h| h[:role] == 'assistant' }
      return characters.first unless last_entry

      last_speaker_name = last_entry[:name]
      last_character = characters.find { |c| c.name.parameterize == last_speaker_name }

      current_index = characters.index(last_character) || -1
      next_index = (current_index + 1) % characters.length
      characters[next_index]
    end

    def archetype_guidance(archetype)
      case archetype.to_s.downcase
      when 'protagonist'
        "Drive the scene forward. Take initiative. Be goal-oriented."
      when 'antagonist'
        "Create conflict. Challenge others. Present obstacles."
      when 'guardian'
        "Provide help and wisdom. Support others. Offer guidance."
      when 'contagonist'
        "Create complications. Tempt or mislead. Be unpredictable."
      when 'reason'
        "Be logical and analytical. Think things through. Provide rational perspective."
      when 'emotion'
        "Lead with feelings. Be impulsive. Express emotions openly."
      when 'sidekick'
        "Be supportive and loyal. Follow the lead. Provide companionship."
      when 'skeptic'
        "Question everything. Express doubt. Be cautious and wary."
      else
        "Stay true to your character's personality and motivations."
      end
    end

    def load_skill_doc
      skill_path = WritersRoom::Engine.root.join('skills', 'scene_director', 'SKILL.md')
      File.exist?(skill_path) ? File.read(skill_path) : nil
    end
    
    def estimate_cost(model, usage)
      # Rough cost estimates per 1M tokens (input/output)
      costs = {
        'anthropic/claude-3.5-sonnet' => { input: 3.0, output: 15.0 },
        'anthropic/claude-3.5-haiku' => { input: 0.25, output: 1.25 },
        'google/gemini-2.0-flash-exp' => { input: 0.075, output: 0.30 },
        'gryphe/mythomax-l2-13b' => { input: 0.20, output: 0.20 },
        'nousresearch/hermes-3-llama-3.1-405b' => { input: 3.5, output: 3.5 },
        'nousresearch/hermes-3-llama-3.1-405b:free' => { input: 0.0, output: 0.0 },
        'meta-llama/llama-3.3-70b-instruct:free' => { input: 0.0, output: 0.0 }
      }
      
      model_costs = costs[model] || { input: 0.50, output: 0.50 }
      
      input_tokens = usage['prompt_tokens'] || usage[:prompt_tokens] || 0
      output_tokens = usage['completion_tokens'] || usage[:completion_tokens] || 0
      
      input_cost = (input_tokens / 1_000_000.0) * model_costs[:input]
      output_cost = (output_tokens / 1_000_000.0) * model_costs[:output]
      
      input_cost + output_cost
    end

    # Process scene experience for character evolution
    def process_character_evolution
      return unless @character_dialog.present?

      scene.characters.each do |character|
        next unless character.profile.present?
        next unless @character_dialog[character.id].present?

        begin
          engine = CharacterProfile::EvolutionEngine.new(character.profile)
          if @subtext_engine&.active?
            engine.process_scene_experience(
              character,
              scene,
              @character_dialog[character.id],
              subtext_engine: @subtext_engine
            )
          else
            engine.process_scene_experience(
              character,
              scene,
              @character_dialog[character.id],
              subtext_engine: nil
            )
          end

          # Voice training: learn from scene dialog
          if character.profile.personality_card
            @character_dialog[character.id].each do |line|
              character.profile.personality_card.learn_from_scene(scene.name, line)
            end
          end

          Rails.logger.info("Processed evolution for #{character.name}")
        rescue => e
          Rails.logger.error("Evolution processing failed for #{character.name}: #{e.message}")
        end
      end
    end

    def run_subtext_simulation
      return unless @subtext_engine&.active?
      # No-op: Subtext simulation runs inline during dialog loop, not post-hoc
    end

    def should_end_scene?(last_dialog, turn)
      # End if we've reached max turns
      return true if turn >= @max_turns - 1

      # End if dialog contains ending phrases
      ending_phrases = [
        'goodbye', 'farewell', 'the end', 'scene ends',
        'walks away', 'exits', 'leaves'
      ]

      ending_phrases.any? { |phrase| last_dialog.downcase.include?(phrase) }
    end

    def add_dialog(character_name, text, character_id: nil)
      @transcript << {
        type: 'dialog',
        character: character_name,
        character_id: character_id,
        text: text,
        timestamp: Time.current
      }
    end

    def add_stage_direction(text)
      @transcript << {
        type: 'direction',
        text: text,
        timestamp: Time.current
      }
    end

    def format_transcript
      output = []

      @transcript.each do |entry|
        case entry[:type]
        when 'dialog'
          output << "**#{entry[:character]}:** #{entry[:text]}"
          output << ""
        when 'direction'
          output << entry[:text]
          output << ""
        end
      end

      output.join("\n")
    end

    def handle_error(error)
      Rails.logger.error("Scene execution error: #{error.message}")
      Rails.logger.error(error.backtrace.join("\n")) if error.backtrace

      @errors << error.message

      scene.update!(
        status: 'failed',
        completed_at: Time.current,
        transcript: format_error_transcript(error)
      )
    end

    def format_error_transcript(error)
      <<~TRANSCRIPT
				# Scene Execution Failed

				**Error:** #{error.message}

				**Partial Transcript:**

				#{format_transcript}

				---

				*Scene failed at #{Time.current.strftime('%Y-%m-%d %H:%M:%S')}*
				*Duration: #{scene.duration&.round(2)} seconds*
      TRANSCRIPT
    end
  end
end
