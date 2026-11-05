module WritersRoom
  class SubtextBehaviorEngine
    class DebugInspector
      attr_reader :engine

      def initialize(engine)
        @engine = engine
      end

      def inspect_character(character)
        agent = engine.get_agent(character.subtext_agent_id)
        return nil unless agent

        {
          agent_id: agent.id,
          dimensions: inspect_dimensions(agent),
          effective_state: agent.effective_state || {},
          profile_state: agent.profile_state,
          event_count: Subtext::Events::EventStore.stream_for(agent.id).to_a.size,
          narrative_events: engine.event_trigger.fired_events.select { |e| e[:character_id] == character.id }
        }
      end

      def inspect_scene(scene)
        interactions = engine.interaction_hierarchy
        temporal = interactions.scene_interactions[scene.id]
        {
          scene_id: scene.id,
          phase: scene.current_phase,
          temporal_interaction: temporal ? {
            id: temporal.interaction_id,
            status: temporal.status,
            participants: temporal.participants.map(&:id)
          } : nil,
          agents: scene.characters.map { |c| inspect_character(c) }.compact
        }
      end

      def full_report(characters)
        lines = []
        lines << "=== Subtext Debug Report ==="
        lines << "Engine active: #{engine.active?}"
        lines << "Agents registered: #{engine.agents.size}"
        lines << ""

        characters.each do |character|
          info = inspect_character(character)
          if info
            lines << "Character: #{character.name} (#{character.narrative_role})"
            info[:dimensions].each do |d|
              lines << "  #{d[:name]} (#{d[:type]}):"
              d[:state].each { |k, v| lines << "    #{k}: #{v.inspect}" }
            end
            lines << "  Effective state: #{info[:effective_state].inspect}"
            lines << "  Events: #{info[:event_count]}"
            if info[:narrative_events]&.any?
              lines << "  Narrative events:"
              info[:narrative_events].each { |e| lines << "    - #{e[:event]} (turn #{e[:turn]})" }
            end
            lines << ""
          end
        end
        lines.join("\n")
      end

      private

      def inspect_dimensions(agent)
        agent.profile.dimensions.map do |name, dim|
          { name: name, type: dim.class.name.split('::').last, state: dim.current_state }
        end
      end
    end
  end
end
