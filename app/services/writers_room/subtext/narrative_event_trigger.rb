module WritersRoom
  class SubtextBehaviorEngine
    class NarrativeEventTrigger
      THRESHOLDS = {
        betrayal: {
          conditions: ->(state, dialog) {
            (state[:trust] && state[:trust] < 2.0) &&
            dialog.match?(/betray|lie|trick|deceive|backstab/i)
          },
          effects: { trust: -2.0, cynicism: +1.5, anxiety: +1.0 },
          spawns_reflection: true
        },
        epiphany: {
          conditions: ->(state, dialog) {
            (state[:hope] && state[:hope] > 8.5) &&
            dialog.match?(/understand|realize|see now|truth|epiphany/i)
          },
          effects: { hope: +0.5, confidence: +1.0, anxiety: -1.0 },
          spawns_reflection: true
        },
        breakdown: {
          conditions: ->(state, dialog) {
            (state[:anxiety] && state[:anxiety] > 9.0) &&
            dialog.match?(/can't|break|overwhelm|too much|falling apart/i)
          },
          effects: { anxiety: +0.5, exhaustion: +2.0, emotional_openness: +1.0 },
          spawns_reflection: true
        },
        reconciliation: {
          conditions: ->(state, dialog) {
            (state[:trust] && state[:trust] > 7.0 && state[:trust] < 9.0) &&
            dialog.match?(/sorry|forgive|my fault|apologize|i was wrong/i)
          },
          effects: { trust: +1.0, hope: +0.5, cynicism: -1.0 },
          spawns_reflection: false
        },
        defiance: {
          conditions: ->(state, dialog) {
            (state[:confidence] && state[:confidence] > 8.0) &&
            dialog.match?(/no|won't|refuse|never|not going to/i)
          },
          effects: { confidence: +0.5, anxiety: +0.3, exhaustion: +0.5 },
          spawns_reflection: false
        }
      }.freeze

      attr_reader :engine, :fired_events

      def initialize(engine)
        @engine = engine
        @fired_events = []
      end

      def check(character, dialog, scene_state)
        agent = engine.get_agent(character.subtext_agent_id)
        return [] unless agent

        state = agent.effective_state || {}
        events = []

        THRESHOLDS.each do |event_name, config|
          next if @fired_events.any? { |e| e[:event] == event_name && e[:character_id] == character.id }

          if config[:conditions].call(state, dialog)
            event = {
              event: event_name,
              character_id: character.id,
              character_name: character.name,
              scene_id: scene_state[:scene_id],
              turn: scene_state[:turn],
              effects: config[:effects],
              timestamp: Time.current
            }
            events << event
            @fired_events << event

            apply_effects(agent, config[:effects])

            if config[:spawns_reflection]
              engine.interaction_hierarchy.spawn_reflective!(
                scene_state[:scene_id], agent, event_name.to_s)
            end

            Rails.logger.info("[NarrativeEvent] #{event_name} triggered for #{character.name}")
          end
        end

        events
      end

      def apply_dialog_effects(agent, dialog_line, scene_state)
        # Subtle state drift from dialog content (not threshold-triggered)
        text = dialog_line.downcase

        deltas = {}
        deltas[:trust] = -0.3 if text.match?(/lie|deceive|trick/)
        deltas[:trust] = +0.2 if text.match?(/trust|believe|honest/)
        deltas[:cynicism] = +0.2 if text.match?(/whatever|doesn't matter|pointless/)
        deltas[:hope] = +0.2 if text.match?(/hope|maybe|possible|future/)
        deltas[:anxiety] = +0.3 if text.match?(/afraid|scared|worried|can't/)
        deltas[:confidence] = +0.2 if text.match?(/i will|i can|definitely|absolutely/)
        deltas[:exhaustion] = +0.1  # Every line slightly exhausts
        deltas[:emotional_openness] = +0.2 if text.match?(/feel|i think|i want|i need/)

        return if deltas.empty?

        pref = agent.profile&.dimension(:pref)
        return unless pref

        deltas.each do |metric, delta|
          current = pref.current_state.dig(:preferences, :global, metric) || 5.0
          new_val = (current + delta).clamp(0.0, 10.0)
          pref.set_preference(metric, new_val)
        end

        Subtext::Events::EventStore.append(
          agent.id,
          event_type: "dialog_state_delta",
          payload: { deltas: deltas, dialog_snippet: dialog_line[0..100] })
      end

      private

      def apply_effects(agent, effects)
        pref = agent.profile&.dimension(:pref)
        return unless pref

        effects.each do |metric, delta|
          current = pref.current_state.dig(:preferences, :global, metric) || 5.0
          new_val = (current + delta).clamp(0.0, 10.0)
          pref.set_preference(metric, new_val)
        end

        Subtext::Events::EventStore.append(
          agent.id,
          event_type: "narrative_event_effects",
          payload: { effects: effects })
      end
    end
  end
end
