module WritersRoom
  class SubtextBehaviorEngine
    class DialogTurnEngine
      attr_reader :engine

      def initialize(engine)
        @engine = engine
      end

      def select_speaker(characters, scene_state)
        return characters.first if characters.size == 1

        scored = characters.map do |character|
          agent = engine.get_agent(character.subtext_agent_id)
          score = agent ? score_agent(agent, character, scene_state) : 0.5
          { character: character, score: score, agent: agent }
        end

        # Weighted random selection — highest score most likely, but not guaranteed
        total = scored.sum { |s| s[:score] }
        return characters.first if total <= 0

        r = rand * total
        cumulative = 0.0
        scored.each do |s|
          cumulative += s[:score]
          return s[:character] if r <= cumulative
        end
        scored.last[:character]
      end

      private

      def score_agent(agent, character, scene_state)
        state = agent.effective_state || {}
        profile = agent.profile
        prefs = profile&.dimension(:pref)&.current_state&.dig(:preferences, :global) || {}

        score = 1.0

        # Anxiety increases urgency to speak (but too much can freeze)
        anxiety = prefs[:anxiety] || 5.0
        score *= (1.0 + (anxiety - 5.0) * 0.1) if anxiety < 8.0
        score *= 0.5 if anxiety >= 8.0  # Panic freeze

        # Confidence increases willingness
        confidence = prefs[:confidence] || 5.0
        score *= (1.0 + (confidence - 5.0) * 0.15)

        # Emotional openness increases desire to share
        openness = prefs[:emotional_openness] || 5.0
        score *= (1.0 + (openness - 5.0) * 0.08)

        # Exhaustion decreases willingness
        exhaustion = prefs[:exhaustion] || 5.0
        score *= (1.0 - (exhaustion - 5.0) * 0.12)

        # Archetype role modifier
        case character.narrative_role
        when 'protagonist'
          score *= 1.3  # Protagonists drive conversation
        when 'antagonist'
          score *= 1.2  # Antagonists provoke
        when 'guardian'
          score *= 0.9  # Guardians speak when needed
        when 'sidekick'
          score *= 0.8  # Sidekicks support, don't lead
        when 'skeptic'
          score *= 1.1  # Skeptics challenge
        end

        # Phase modifier — climax gives more equal footing
        phase = scene_state[:phase]
        if phase == 'climax'
          score = (score + 1.0) / 2.0  # Compress toward equality
        elsif phase == 'opening'
          # Protagonists dominate openings
          score *= character.narrative_role == 'protagonist' ? 1.5 : 0.8
        end

        # Recent speaker penalty — don't let one character dominate
        recent_speakers = scene_state[:dialog_history]&.last(3)&.map { |d| d[:speaker_id] } || []
        if recent_speakers.count(character.id) >= 2
          score *= 0.3  # Heavy penalty for speaking 2+ of last 3 turns
        elsif recent_speakers.last == character.id
          score *= 0.5  # Penalty for speaking last turn
        end

        [score, 0.1].max
      end
    end
  end
end
