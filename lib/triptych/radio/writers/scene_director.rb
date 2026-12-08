# frozen_string_literal: true

require_relative "../../../../app/services/writers_room/scene_director" unless defined?(::WritersRoom::SceneDirector)

module Triptych
  module Radio
    module Writers
      class SceneDirector < ::WritersRoom::SceneDirector
        def initialize(scene, client: nil, director_model: nil, subtext_engine: nil)
          @client = client
          super(scene, director_model: director_model || Triptych::LLM.resolve_model, subtext_engine: subtext_engine)
          configured_turns = scene.respond_to?(:settings) ? (scene.settings.to_h["max_turns"] || scene.settings.to_h[:max_turns]).to_i : 0
          @max_turns = configured_turns if configured_turns.positive?
        end

        private

        def generate_dialog(character, conversation_history)
          model = character.configured_model.presence || Triptych::LLM.resolve_model
          system_prompt = build_enhanced_system_prompt(character)
          user_prompt = build_character_prompt(character, conversation_history)

          if @subtext_engine&.active?
            scene_state = build_scene_state(@turn_count)
            system_prompt = @subtext_engine.enhance_prompt(character, system_prompt, scene_state)
          end

          response = Triptych::LLM.chat(model: model, client: @client).ask(
            user_prompt,
            system: system_prompt,
            temperature: 0.8
          )
          track_llm_call(model, response)
          response.content.strip
        rescue StandardError => e
          Rails.logger.error("Error generating dialog for #{character.name}: #{e.message}") if defined?(Rails)
          @errors << "Dialog generation failed for #{character.name}: #{e.message}"
          fallback_model = Triptych::LLM.resolve_model
          if model != fallback_model
            begin
              response = Triptych::LLM.chat(model: fallback_model, client: @client).ask(
                user_prompt,
                system: system_prompt,
                temperature: 0.8
              )
              track_llm_call(fallback_model, response)
              return response.content.strip
            rescue StandardError => fallback_error
              Rails.logger.error("Fallback dialog generation failed: #{fallback_error.message}") if defined?(Rails)
            end
          end
          "[#{character.name} has no response]"
        end

        def ai_select_speaker(characters, history)
          char_list = characters.map { |c| "- #{c.name} (#{c.archetype || 'character'})" }.join("\n")
          recent = history.select { |h| h[:role] == "assistant" }.last(5).map { |h| h[:content] }.join("\n")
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
          response = Triptych::LLM.chat(model: @director_model, client: @client).ask(
            prompt,
            system: director_system,
            temperature: 0.3
          )
          track_llm_call(@director_model, response)
          name = response.content.strip
          characters.find { |c| c.name.downcase == name.downcase } || fallback_select_speaker(characters, history)
        end

        def track_llm_call(model, response)
          @llm_call_count += 1
          usage = response.raw.is_a?(Hash) ? (response.raw[:usage] || response.raw["usage"]) : nil
          @total_cost += estimate_cost(model, usage) if usage
        end

        def estimate_cost(model, usage)
          explicit = usage[:cost] || usage["cost"] if usage.is_a?(Hash)
          return explicit.to_f if explicit.is_a?(Numeric)
          return 0.0 if model.to_s.end_with?(":free")

          super
        end
      end
    end
  end
end
