module WritersRoom
  # Takes a completed StorySpec (with Q&A context) and generates
  # WritersRoom::Character and WritersRoom::Scene records for the project.
  class ContentGenerator
    include LLMKit

    primary_llm  :sonnet
    fallback_llm :gemini_flash
    source_models_from :openrouter

    attr_reader :story_spec, :project, :errors, :generated

    def initialize(story_spec)
      @story_spec = story_spec
      @project    = story_spec.project
      @errors     = []
      @generated  = { characters: [], scenes: [], summary: '' }
    end

    def generate!
      story_spec.update!(status: 'generating')

      character_data = generate_characters
      scene_data     = generate_scenes(character_data)
      summary        = generate_project_summary

      persist_characters(character_data)
      persist_scenes(scene_data)

      project.update!(description: summary) if project.description.blank?

      story_spec.update!(
        status:             'completed',
        generated_entities: {
          'characters' => character_data,
          'scenes'     => scene_data,
          'summary'    => summary
        }
      )

      @generated[:summary] = summary
      true
    rescue => e
      handle_error(e)
      story_spec.update!(status: 'chatting')
      false
    end

    private

    # ─────────────────────────────────────── character generation ──

    def generate_characters
      prompt = <<~PROMPT
        Based on the following story spec and the Q&A consultation below, generate a complete list of characters for this story.

        ## Story Spec
        #{story_spec.raw_content}

        ## Consultation Q&A
        #{qa_summary}

        ---
        Return a JSON array of character objects. Each object must have:
        - "name": string (full name, no TBD)
        - "archetype": one of [protagonist, antagonist, guardian, contagonist, reason, emotion, sidekick, skeptic]
        - "description": 2-3 sentence description of who they are
        - "voice_style": brief note on how they speak/write (e.g. "clinical and precise", "conspiratorial, riddled with ellipses")
        - "system_prompt": a 150-200 word in-character system prompt for an LLM to play this character
        - "core_traits": array of 3-5 defining traits
        - "arc_type": one of [redemption, fall, coming_of_age, disillusionment, corruption, enlightenment, transformation, stasis]
        - "psychological_state": object with keys cynicism, hope, anxiety, confidence, trust, exhaustion, emotional_openness — each a float 0.0-10.0
        - "subtext": object with "fears" (array) and "desires" (array)
        - "constitution": object with "core_values" (array), "stated_beliefs" (array), "actual_beliefs" (array)

        Return ONLY valid JSON. No markdown fences, no explanation.
      PROMPT

      raw = call_llm(character_system_prompt, prompt)
      parse_json(raw, fallback: [])
    end

    def character_system_prompt
      <<~SYS
        You are a master character designer. You create psychologically rich, internally consistent characters whose public face differs from their private truth. Every character you design has hidden depths, contradictions, and a clear role in the story.
      SYS
    end

    # ─────────────────────────────────────────── scene generation ──

    def generate_scenes(character_data)
      char_names = character_data.map { |c| c['name'] }.join(', ')

      prompt = <<~PROMPT
        Based on the story spec and Q&A below, generate the initial scene outlines for this story.
        Characters available: #{char_names}

        ## Story Spec (phases/structure)
        #{extract_structure_section}

        ## Consultation Q&A
        #{qa_summary}

        ---
        Generate exactly 6-8 scenes covering the narrative arc. Return a JSON array of scene objects. Each must have:
        - "name": string — evocative scene title
        - "description": 2-3 sentences about what happens
        - "setup": 3-5 sentences that would be given to an AI director to run this scene
        - "phase": one of [setup, rising_action, climax, falling_action, resolution]
        - "character_names": array of character names who appear (must match names from available characters)
        - "narrative_purpose": 1 sentence explaining this scene's function in the larger story

        Return ONLY valid JSON. No markdown fences, no explanation.
      PROMPT

      raw = call_llm(scene_system_prompt, prompt)
      parse_json(raw, fallback: [])
    end

    def scene_system_prompt
      <<~SYS
        You are a master narrative architect. You design scenes that feel real, unscripted, and deeply interconnected. Every scene you create advances the story, rewards engagement, and deepens the themes. Scenes should form a coherent arc when experienced sequentially.
      SYS
    end

    def extract_structure_section
      sections = story_spec.parsed_sections || {}
      structure_keys = sections.keys.select { |k| k.to_s.match?(/mission|phase|progression|structure/i) }
      structure_keys.map { |k| "### #{k}\n#{sections[k]}" }.join("\n\n")[0, 2000]
    end

    # ──────────────────────────────────────── project summary ──

    def generate_project_summary
      prompt = <<~PROMPT
        Write a compelling 3-paragraph project description for the following story spec + Q&A.
        This will be used as the project's description in a writing tool.
        Start with the core concept, describe the player/reader experience, then explain the emotional journey.
        Keep it under 250 words.

        ## Spec Title
        #{story_spec.title}

        ## Q&A
        #{qa_summary}

        ## Raw Spec (first 1500 chars)
        #{story_spec.raw_content.first(1500)}
      PROMPT

      call_llm('You are a master narrative strategist writing concise, evocative story descriptions.', prompt)
    rescue StandardError
      "#{story_spec.title} — generated from spec."
    end

    # ─────────────────────────────────────────────── persistence ──

    def persist_characters(character_data)
      character_data.each do |char_data|
        next unless char_data['name'].present?

        character = project.characters.find_or_initialize_by(name: char_data['name'])
        character.assign_attributes(
          description:  char_data['description'],
          archetype:    normalize_archetype(char_data['archetype']),
          voice_style:  char_data['voice_style'],
          system_prompt: char_data['system_prompt'],
          personality:  { 'core_traits' => char_data['core_traits'] }
        )

        if character.save
          @generated[:characters] << character
          update_character_profile(character, char_data)
        else
          @errors << "Failed to save character #{char_data['name']}: #{character.errors.full_messages.join(', ')}"
        end
      end
    end

    def update_character_profile(character, char_data)
      profile = character.profile || character.build_profile
      profile.assign_attributes(
        arc_type:            normalize_arc_type(char_data['arc_type']),
        core_traits:         char_data['core_traits'] || [],
        psychological_state: normalize_psych_state(char_data['psychological_state']),
        subtext:             char_data['subtext'] || {},
        constitution:        char_data['constitution'] || {}
      )
      profile.save
    rescue => e
      Rails.logger.warn "Profile update failed for #{character.name}: #{e.message}"
    end

    def persist_scenes(scene_data)
      scene_data.each do |scene_info|
        next unless scene_info['name'].present?

        scene = project.scenes.find_or_initialize_by(name: scene_info['name'])
        scene.assign_attributes(
          description: scene_info['description'],
          setup:       scene_info['setup'],
          status:      'draft'
        )

        # Map character names to IDs
        char_ids = resolve_character_ids(scene_info['character_names'] || [])
        scene.character_ids = char_ids

        if scene.save
          @generated[:scenes] << scene
        else
          @errors << "Failed to save scene #{scene_info['name']}: #{scene.errors.full_messages.join(', ')}"
        end
      end
    end

    def resolve_character_ids(names)
      names.filter_map do |name|
        project.characters.find_by(name: name)&.id
      end
    end

    # ──────────────────────────────────────────────────── helpers ──

    def qa_summary
      story_spec.answered_questions.map do |aq|
        "Q: #{aq['question']}\nA: #{aq['answer']}"
      end.join("\n\n").presence || 'No Q&A recorded yet.'
    end

    def call_llm(system_prompt, user_prompt)
      model = resolve_llm(:primary) || resolve_llm(:fallback)
      response = RubyLLM.chat(model: model).ask(
        system: system_prompt,
        user:   user_prompt,
        temperature: 0.7
      )
      response.content.strip
    end

    def parse_json(raw, fallback:)
      # Strip any accidental markdown fences
      cleaned = raw.gsub(/\A```(?:json)?\n?/, '').gsub(/\n?```\z/, '').strip
      JSON.parse(cleaned)
    rescue JSON::ParserError => e
      Rails.logger.error "ContentGenerator JSON parse error: #{e.message}\nRaw: #{raw.first(300)}"
      @errors << "JSON parse error: #{e.message}"
      fallback
    end

    def normalize_archetype(value)
      valid = Character::ARCHETYPES
      v = value.to_s.downcase.strip
      valid.include?(v) ? v : 'protagonist'
    end

    def normalize_arc_type(value)
      valid = CharacterProfile::ARC_TYPES
      v = value.to_s.downcase.strip
      valid.include?(v) ? v : 'transformation'
    end

    def normalize_psych_state(hash)
      metric_keys = %w[cynicism hope anxiety confidence trust exhaustion emotional_openness]
      defaults = metric_keys.each_with_object({}) { |k, h| h[k] = 5.0 }
      result = defaults.merge(hash.is_a?(Hash) ? hash.slice(*metric_keys) : {})
      result['last_updated'] = Time.current.iso8601
      result
    end

    def handle_error(error)
      msg = "ContentGenerator error: #{error.message}"
      Rails.logger.error "#{msg}\n#{error.backtrace&.first(5)&.join("\n")}"
      @errors << msg
    end
  end
end
