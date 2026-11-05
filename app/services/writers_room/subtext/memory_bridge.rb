module WritersRoom
  class SubtextBehaviorEngine
    class MemoryBridge
      attr_reader :engine

      def initialize(engine)
        @engine = engine
      end

      def sync_scene!(scene)
        scene.characters.each do |character|
          agent = engine.get_agent(character.subtext_agent_id)
          next unless agent && character.profile

          sync_events_to_memories(agent, character, scene)
          sync_state_to_profile(agent, character)
        end
      end

      private

      def sync_events_to_memories(agent, character, scene)
        stream = Subtext::Events::EventStore.stream_for(agent.id).to_a
        return if stream.empty?

        stream.each do |event|
          case event.event_type
          when 'narrative_event_effects'
            create_event_memory(character, scene, event)
          when 'dialog_state_delta'
            create_formation_memory(character, scene, event)
          when 'scene_phase_changed'
            create_meta_memory(character, scene, event)
          when 'reflective_optimization_complete'
            create_recall_memory(character, scene, event)
          when 'hybrid_interaction_transition'
            create_event_memory(character, scene, event)
          when 'collective_influence_applied'
            create_secondary_memory(character, scene, event)
          end
        end
      end

      def create_event_memory(character, scene, event)
        Memory::EventMemory.create!(
          character_profile: character.profile,
          source: scene,
          content: "Subtext event: #{event.event_type} — #{event.payload.inspect}",
          emotional_intensity: (event.payload[:effects]&.values&.map(&:abs)&.sum) || 0.5,
          recall_triggers: extract_triggers(event),
          memorable: true
        )
      end

      def create_formation_memory(character, scene, event)
        Memory::FormationMemory.create!(
          character_profile: character.profile,
          source: scene,
          content: "Formed during #{scene.name}: #{event.payload[:dialog_snippet]}",
          emotional_intensity: 0.3,
          recall_triggers: ['dialog', scene.name],
          memorable: false
        )
      end

      def create_meta_memory(character, scene, event)
        return unless character.profile
        Memory::MetaMemory.create!(
          character_profile: character.profile,
          source: scene,
          content: "Scene phase changed to #{event.payload[:phase]} in #{scene.name}",
          emotional_intensity: 0.2,
          recall_triggers: ['phase_change', event.payload[:phase]],
          memorable: false
        )
      end

      def create_recall_memory(character, scene, event)
        Memory::RecallMemory.create!(
          character_profile: character.profile,
          source: scene,
          content: "Reflective introspection during #{scene.name}",
          emotional_intensity: 0.5,
          recall_triggers: ['reflection', 'introspection'],
          memorable: true
        )
      end

      def create_secondary_memory(character, scene, event)
        Memory::SecondaryMemory.create!(
          character_profile: character.profile,
          source: scene,
          content: "Peer influence felt during #{scene.name}",
          emotional_intensity: 0.3,
          recall_triggers: ['collective', 'peer_influence'],
          memorable: false
        )
      end

      def sync_state_to_profile(agent, character)
        character.profile.sync_from_subtext!(agent.effective_state || {})
      end

      def extract_triggers(event)
        triggers = []
        triggers += event.payload[:effects]&.keys&.map(&:to_s) if event.payload[:effects]
        triggers << event.payload[:phase] if event.payload[:phase]
        triggers.uniq.compact
      end
    end
  end
end
