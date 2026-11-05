module WritersRoom
  class SubtextBehaviorEngine
    class InteractionHierarchy
      attr_reader :ecosystem_interaction, :scene_interactions

      def initialize(subtext_workspace)
        @subtext_workspace = subtext_workspace
        @scene_interactions = {}
        @ecosystem_interaction = nil
        @reflective_interactions = []
      end

      def start_project!
        @ecosystem_interaction = Subtext::Interactions::EcosystemInteraction.new(
          'writers_room_project', @subtext_workspace, [], config: {})
        @ecosystem_interaction.register_with_workspace
        @ecosystem_interaction
      end

      def start_scene!(scene_id, participants, checkpoints)
        total = checkpoints.size
        temporal = Subtext::Interactions::TemporalInteraction.new(
          "scene_#{scene_id}", @subtext_workspace, participants,
          checkpoints: checkpoints.each_with_index.map { |p, i| { name: p, time: (i + 1).to_f / total } })
        temporal.register_with_workspace
        @scene_interactions[scene_id] = temporal
        temporal
      end

      def advance_to_phase!(scene_id, phase)
        temporal = @scene_interactions[scene_id]
        return unless temporal
        Subtext::Events::EventStore.append(
          "subtext.system",
          event_type: "scene_phase_changed",
          payload: { scene_id: scene_id, phase: phase, interaction_id: temporal.interaction_id })
      end

      def spawn_reflective!(scene_id, agent, trigger)
        reflective = Subtext::Interactions::ReflectiveInteraction.new(
          "reflection_#{scene_id}_#{agent.id}", @subtext_workspace, [agent], config: { trigger: trigger })
        reflective.register_with_workspace
        @reflective_interactions << reflective
        reflective
      end

      def spawn_hybrid!(scene_id, participants, primary_type, secondary_type, threshold)
        hybrid = Subtext::Interactions::HybridInteraction.new(
          "hybrid_#{scene_id}", @subtext_workspace, participants,
          config: { primary_type: primary_type, secondary_type: secondary_type,
                    transition_threshold: threshold })
        hybrid.register_with_workspace
        hybrid
      end

      def end_scene!(scene_id)
        temporal = @scene_interactions.delete(scene_id)
        temporal&.cleanup
      end

      def end_project!
        @scene_interactions.values.each(&:cleanup)
        @scene_interactions.clear
        @reflective_interactions.clear
        @ecosystem_interaction = nil
      end
    end
  end
end
