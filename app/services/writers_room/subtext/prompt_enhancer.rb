module WritersRoom
  class SubtextBehaviorEngine
    class PromptEnhancer
      attr_reader :stack_manager

      def initialize(stack_manager)
        @stack_manager = stack_manager
      end

      def enhance(character, subtext_agent, base_prompt, scene_state)
        sections = []

        behavioral_state = compute_behavioral_state(subtext_agent, character, scene_state)
        sections << behavioral_state_section(behavioral_state) if behavioral_state.any?

        instructions = @stack_manager.phase_instructions(
          character.narrative_role, scene_state[:phase])
        sections << instructions_section(instructions) if instructions

        dim_context = dimension_context(subtext_agent)
        sections << dimension_section(dim_context) if dim_context.any?

        collective = collective_section(subtext_agent)
        sections << collective if collective

        emotional = emotional_guidance_section(behavioral_state)
        sections << emotional if emotional

        cuff_context = cuff_section(subtext_agent)
        sections << cuff_context if cuff_context

        enhanced = sections.join("\n\n")
        enhanced.empty? ? base_prompt : "#{base_prompt}\n\n---\n\n## Behavioral Context\n\n#{enhanced}"
      end

      private

      def compute_behavioral_state(subtext_agent, character, scene_state)
        state = @stack_manager.apply_to_agent(
          subtext_agent, scene_state[:phase], character.narrative_role,
          { scene_name: scene_state[:scene_name], turn: scene_state[:turn],
            phase: scene_state[:phase], dialog_history: scene_state[:dialog_history] })
        state.reject { |k, _| [:agent, :phase, :archetype].include?(k) }
      rescue => e
        {}
      end

      def behavioral_state_section(state)
        lines = state.map { |k, v| "- #{k}: #{format_value(v)}" }
        "### Effective Behavioral State\n#{lines.join("\n")}"
      end

      def instructions_section(instructions)
        "### Scene Phase Guidance\n#{instructions.strip}"
      end

      def dimension_context(subtext_agent)
        context = {}
        profile = subtext_agent.profile
        return context unless profile&.respond_to?(:dimension)

        pref = profile.dimension(:pref)
        if pref
          prefs = pref.current_state.dig(:preferences, :global) || {}
          context[:cynicism] = prefs[:cynicism] if prefs[:cynicism]
          context[:hope] = prefs[:hope] if prefs[:hope]
          context[:trust] = prefs[:trust] if prefs[:trust]
          context[:confidence] = prefs[:confidence] if prefs[:confidence]
          context[:anxiety] = prefs[:anxiety] if prefs[:anxiety]
          context[:emotional_openness] = prefs[:emotional_openness] if prefs[:emotional_openness]
        end

        roles = profile.dimension(:roles)
        if roles
          role_state = roles.current_state
          context[:role_modifiers] = role_state[:role_modifiers] if role_state[:role_modifiers]&.any?
        end

        context
      end

      def dimension_section(context)
        lines = context.map { |k, v| "- #{k}: #{format_value(v)}" }
        "### Dimensional Context\n#{lines.join("\n")}"
      end

      def collective_section(subtext_agent)
        state = subtext_agent.effective_state || {}
        return nil unless state[:collective_influence]
        vector = state[:collective_influence]
        lines = vector.map { |k, v| "- #{k}: #{format_value(v)}" }
        "### Collective Emotional Atmosphere\nThe emotional climate of the scene:\n#{lines.join("\n")}"
      end

      def emotional_guidance_section(state)
        guidance = []
        cynicism = state[:cynicism]
        hope = state[:hope]
        anxiety = state[:anxiety]
        trust = state[:trust]
        confidence = state[:confidence]
        openness = state[:emotional_openness]

        if anxiety && anxiety > 7.0
          guidance << "- You feel anxious and on edge. Your words may be shorter, more defensive."
        elsif anxiety && anxiety < 3.0
          guidance << "- You feel calm and secure. You speak more freely."
        end

        if trust && trust < 3.0
          guidance << "- You distrust the others deeply. You may deflect or probe for hidden motives."
        elsif trust && trust > 8.0
          guidance << "- You feel strong trust toward the others. You're willing to be vulnerable."
        end

        if cynicism && cynicism > 7.0
          guidance << "- You feel jaded and world-weary. Sarcasm and bitter observations come naturally."
        elsif hope && hope > 7.0
          guidance << "- You feel hopeful and optimistic. You look for the best in situations."
        end

        if confidence && confidence > 7.0
          guidance << "- You feel confident and assertive. You take charge of the conversation."
        elsif confidence && confidence < 3.0
          guidance << "- You feel unsure of yourself. You hesitate and defer to others."
        end

        if openness && openness > 7.0
          guidance << "- You feel emotionally open. You may share feelings you'd normally hide."
        elsif openness && openness < 3.0
          guidance << "- You feel guarded. You keep your feelings to yourself."
        end

        guidance.any? ? "### Emotional Guidance\n#{guidance.join("\n")}" : nil
      end

      def cuff_section(subtext_agent)
        profile = subtext_agent.profile
        return nil unless profile&.respond_to?(:dimension)
        cuffs = profile.dimension(:cuffs)
        return nil unless cuffs
        state = cuffs.current_state
        return nil unless state[:active_violations]&.any?
        violations = state[:active_violations].map { |v| "- #{v[:description] || v[:name]}" }
        "### Behavioral Constraints Active\nYou feel tension around these values:\n#{violations.join("\n")}"
      end

      def format_value(value)
        case value
        when Float then value.round(2).to_s
        when Array then value.join(", ")
        when Hash then value.map { |k, v| "#{k}=#{v}" }.join(", ")
        else value.to_s
        end
      end
    end
  end
end
