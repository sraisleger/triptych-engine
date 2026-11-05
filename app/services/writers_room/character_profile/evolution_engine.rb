module WritersRoom
  module CharacterProfile
    class EvolutionEngine
      DECAY_RATE = 0.01  # Atrophy without activity
      GROWTH_RATE = 0.05  # Learning from experience

      attr_reader :profile

      def initialize(profile)
        @profile = profile
      end

      # Process a scene experience and update the character
      # When subtext_engine is active, reads state from Subtext EventStore
      # instead of analyzing dialog text.
      def process_scene_experience(character, scene, dialog_data, subtext_engine: nil)
        if subtext_engine&.active?
          process_with_subtext(character, scene, subtext_engine)
        else
          process_without_subtext(character, scene, dialog_data)
        end
      end

      private

      def process_without_subtext(_character, scene, character_dialog_lines, outcomes = {})
        # Extract events from the scene
        events = extract_events(scene, character_dialog_lines, outcomes)

        # Calculate emotional impact
        impact = calculate_emotional_impact(events)

        # === NEW: Create EventMemory (ground truth) ===
        event_memory = create_event_memory(scene, events, impact)

        # === NEW: Form character's subjective memory ===
        memory_engine = MemoryEngine.new(profile)
        formation = memory_engine.form_memory_from_event(
          event_memory,
          emotional_impact: impact
        )

        # Tag the memory
        tag_memory(formation, events, scene)

        # Create memory of the scene
        memorable = determine_if_memorable(events, impact)
        recall_triggers = extract_recall_triggers(events, character_dialog_lines)

        summary = formation.content  # Use formed memory, not ground truth

        # Add to activity feed (this will also update psychological state)
        profile.add_experience(
          scene: scene,
          summary: summary,
          emotional_impact: impact,
          memorable: memorable,
          recall_triggers: recall_triggers
        )

        # Check for significant personality shifts
        check_for_personality_evolution(impact)

        # Update arc progress if applicable
        update_arc_progress(events, impact) if profile.arc_type.present?

        profile
      end

      def process_with_subtext(character, scene, subtext_engine)
        agent = subtext_engine.get_agent(character.subtext_agent_id)
        return unless agent

        # Capture pre-scene state BEFORE syncing
        before_state = character.profile.psychological_state.dup

        # Read event stream for this scene
        stream = Subtext::Events::EventStore.stream_for(agent.id).to_a

        # Extract events from Subtext event stream
        events = stream.select { |e| e.event_type.in?(SUBTEXT_EVENT_TYPES) }
        emotional_impact = calculate_subtext_emotional_impact(events)

        # Update arc progress from state changes
        state = agent.effective_state || {}
        update_arc_from_state(character, state)

        # Update psychological state (already synced by MemoryBridge, but ensure)
        character.profile.sync_from_subtext!(state)

        # Record evolution entry with actual before/after states
        character.profile.record_evolution(
          change_type: 'scene_processing',
          from: before_state.except('last_updated'),
          to: character.profile.psychological_state.except('last_updated'),
          trigger: "Subtext-processed scene: #{scene.name}"
        )
      end

      def calculate_subtext_emotional_impact(events)
        narrative_events = events.select { |e| e.event_type == 'narrative_event_effects' }
        return 0.0 if narrative_events.empty?

        narrative_events.sum do |event|
          effects = event.payload[:effects] || {}
          effects.values.map(&:abs).sum
        end
      end

      def update_arc_from_state(character, state)
        arc_type = character.profile&.arc_type || 'stasis'
        case arc_type
        when 'redemption'
          progress = (state[:hope] || 5.0) / 10.0
          character.profile.update_arc_progress(progress)
        when 'fall'
          progress = 1.0 - ((state[:confidence] || 5.0) / 10.0)
          character.profile.update_arc_progress(progress)
        when 'transformation'
          progress = ((state[:emotional_openness] || 5.0) + (state[:hope] || 5.0)) / 20.0
          character.profile.update_arc_progress(progress)
        end
      end

      SUBTEXT_EVENT_TYPES = %w[
        narrative_event_effects dialog_state_delta scene_phase_changed
        reflective_optimization_complete hybrid_interaction_transition
        collective_influence_applied
      ].freeze

      # --- existing private methods below ---

      # Extract meaningful events from scene

      def extract_events(scene, dialog_lines, outcomes = {})
        events = []

        # Analyze dialog for event types
        dialog_text = dialog_lines.join(" ").downcase

        # Betrayal indicators
        if dialog_text.match?(/betray|lie|trick|deceive|backstab/)
          events << { type: :betrayal, intensity: 0.7, context: "Betrayal occurred in scene" }
        end

        # Kindness/support indicators
        if dialog_text.match?(/thank|help|support|care|friend/)
          events << { type: :kindness_received, intensity: 0.5, context: "Received support" }
        end

        # Success/achievement
        if dialog_text.match?(/did it|solved|success|won|figured it out/)
          events << { type: :success, intensity: 0.6, context: "Achieved goal" }
        end

        # Failure/setback
        if dialog_text.match?(/failed|lost|wrong|mistake|too late/)
          events << { type: :failure, intensity: 0.5, context: "Experienced setback" }
        end

        # Conflict
        if dialog_text.match?(/you're wrong|liar|stop|don't|shouldn't/)
          events << { type: :conflict, intensity: 0.4, context: "Engaged in conflict" }
        end

        # Add outcomes if provided
        events += outcomes[:events] if outcomes[:events]

        events
      end

      # Calculate how events affect psychological state
      def calculate_emotional_impact(events)
        impact = Hash.new(0.0)

        events.each do |event|
          intensity = event[:intensity] || 0.5

          case event[:type]
          when :betrayal
            impact['trust'] += -(intensity * sensitivity_factor('trust'))
            impact['cynicism'] += (intensity * sensitivity_factor('cynicism'))
            impact['anxiety'] += (intensity * 0.5)

          when :kindness_received
            impact['hope'] += (intensity * sensitivity_factor('hope'))
            impact['emotional_openness'] += (intensity * 0.5)
            impact['trust'] += (intensity * 0.3)

          when :success
            impact['confidence'] += intensity
            impact['exhaustion'] += -(intensity * 0.3)
            impact['hope'] += (intensity * 0.2)

          when :failure
            impact['anxiety'] += intensity
            impact['confidence'] += -(intensity * 0.5)
            impact['exhaustion'] += (intensity * 0.2)

          when :conflict
            impact['anxiety'] += (intensity * 0.3)
            impact['exhaustion'] += (intensity * 0.4)
          end
        end

        # Apply constitution filters (beliefs affect emotional response)
        apply_constitution_filters(impact)

        # Apply core trait modifiers
        apply_core_trait_modifiers(impact)

        impact
      end

      # How sensitive is character to changes in this metric?
      def sensitivity_factor(metric)
        current_value = profile.state_value(metric)

        # Extreme values are harder to change
        if current_value >= 9.0
          0.5  # Half effect when already very high
        elsif current_value <= 1.0
          0.5  # Half effect when already very low
        elsif current_value >= 7.0 || current_value <= 3.0
          0.75  # Reduced effect near extremes
        else
          1.0  # Normal effect in middle range
        end
      end

      # Constitution affects how events are processed
      def apply_constitution_filters(impact)
        return impact unless profile.constitution.present?

        # Core values provide resistance to certain changes
        if profile.constitution['core_values']&.include?("Hope in humanity")
          # Resistance to cynicism increase
          impact['cynicism'] *= 0.7 if impact['cynicism'] > 0
        end

        if profile.constitution['core_values']&.include?("Trust no one")
          # Resistance to trust increase
          impact['trust'] *= 0.7 if impact['trust'] > 0
        end

        impact
      end

      # Core traits modify emotional responses
      def apply_core_trait_modifiers(impact)
        return impact unless profile.core_traits.present?

        profile.core_traits.each do |trait|
          case trait.downcase
          when /hidden empathy|deep empathy/
            # Empathy makes hope more resilient
            impact['hope'] *= 1.2 if impact['hope'] > 0
          when /cynical|jaded/
            # Natural cynicism amplifies cynical responses
            impact['cynicism'] *= 1.2 if impact['cynicism'] > 0
          when /optimist|idealist/
            # Natural optimism resists hope loss
            impact['hope'] *= 0.8 if impact['hope'] < 0
          end
        end

        impact
      end

      # Should this scene be marked as memorable?
      def determine_if_memorable(events, impact)
        # High emotional impact = memorable
        total_impact = impact.values.map(&:abs).sum
        return true if total_impact > 2.0

        # Significant events = memorable
        significant_events = events.select { |e| e[:intensity] && e[:intensity] > 0.6 }
        return true if significant_events.any?

        # Random chance for smaller moments (10%)
        rand < 0.1
      end

      # Extract keywords that should trigger recall of this memory
      def extract_recall_triggers(events, dialog_lines)
        triggers = []

        # Add event types
        triggers += events.map { |e| e[:type].to_s }

        # Extract key phrases from dialog
        dialog_text = dialog_lines.join(" ")

        # Common trigger patterns
        %w[betrayal trust help solved failed confronted discovered].each do |keyword|
          triggers << keyword if dialog_text.downcase.include?(keyword)
        end

        triggers.uniq.compact
      end

      # Generate summary of what happened in scene
      def generate_scene_summary(scene, dialog_lines, events)
        summary_parts = []

        # Scene participation
        summary_parts << "Participated in '#{scene.name}'"

        # Major events
        significant = events.select { |e| (e[:intensity] || 0) > 0.5 }
        if significant.any?
          event_types = significant.map { |e| e[:type] }.uniq
          summary_parts << "Experienced: #{event_types.join(', ')}"
        end

        # Dialog count
        summary_parts << "(#{dialog_lines.length} lines of dialog)"

        summary_parts.join(". ")
      end

      # Check if personality should evolve based on significant changes
      def check_for_personality_evolution(impact)
        return unless profile.personality_card.present?

        # If there's a significant shift in cynicism, update personality card
        if impact['cynicism']&.abs&.> 1.0
          current_cynicism = profile.state_value('cynicism')

          if current_cynicism > 8.0 && profile.personality_card.voice_profile['tone']&.match?(/world-weary/)
            # Already reflects cynicism
          elsif current_cynicism < 4.0 && !profile.personality_card.voice_profile['tone']&.match?(/hopeful/)
            # Becoming more hopeful - could update tone
            note_personality_shift("Becoming less cynical, more hopeful")
          end
        end
      end

      # Note a personality shift in evolution history
      def note_personality_shift(description)
        profile.record_evolution(
          change_type: 'personality_shift',
          from: { note: "Previous personality" },
          to: { note: "Evolving personality" },
          trigger: description
        )
      end

      # Update character arc progress
      def update_arc_progress(events, impact)
        progress_delta = 0.0

        case profile.arc_type
        when 'redemption'
          # Progress on redemption through good deeds and hope
          progress_delta += 0.05 if impact['hope'] && impact['hope'] > 0
          progress_delta += 0.05 if events.any? { |e| e[:type] == :kindness_given }

        when 'fall'
          # Fall arc progresses through cynicism and betrayal
          progress_delta += 0.05 if impact['cynicism'] && impact['cynicism'] > 0
          progress_delta += 0.05 if events.any? { |e| e[:type] == :betrayal_committed }

        when 'coming_of_age'
          # Growth through challenges and learning
          progress_delta += 0.05 if events.any? { |e| [ :success, :failure ].include?(e[:type]) }
          progress_delta += 0.03 if impact['confidence'] && impact['confidence'] > 0

        when 'disillusionment'
          # Loss of idealism
          progress_delta += 0.05 if impact['cynicism'] && impact['cynicism'] > 0
          progress_delta += 0.05 if impact['hope'] && impact['hope'] < 0
        end

        profile.advance_arc(progress_delta) if progress_delta > 0
      end

      # === MEMORY SYSTEM HELPERS ===

      # Create EventMemory (ground truth)
      def create_event_memory(scene, events, impact)
        event_description = generate_event_description(scene, events)
        total_impact = impact.values.map(&:abs).sum

        Memory::EventMemory.create!(
          character_profile: profile,
          source: scene,
          content: event_description,
          emotional_intensity: total_impact,
          recall_triggers: extract_event_triggers(events),
          memorable: determine_if_memorable(events, impact)
        )
      end

      # Generate objective event description
      def generate_event_description(scene, events)
        parts = []
        parts << "Scene: #{scene.name}"

        if events.any?
          event_types = events.map { |e| e[:type] }.uniq
          parts << "Events: #{event_types.join(', ')}"

          events.each do |event|
            parts << "- #{event[:context]}" if event[:context]
          end
        end

        parts.join(". ")
      end

      # Extract triggers from events
      def extract_event_triggers(events)
        events.map { |e| e[:type].to_s }.uniq
      end

      # Tag memory with topics and narrative contexts
      def tag_memory(memory, events, scene)
        # General tags from event types
        event_tags = events.map { |e| e[:type].to_s }
        memory.tag_list.add(event_tags)

        # Topic tags (hierarchical)
        topics = extract_topics(events)
        memory.topic_list.add(topics)

        # Narrative context tags
        if scene.respond_to?(:narrative_beat) && scene.narrative_beat.present?
          memory.narrative_context_list.add(scene.narrative_beat)
        end

        memory.save
      end

      # Extract topic tags from events
      def extract_topics(events)
        topics = []

        events.each do |event|
          case event[:type]
          when :betrayal, :trust
            topics << 'relationships/trust'
          when :success, :failure
            topics << 'work/achievement'
          when :kindness_received, :kindness_given
            topics << 'relationships/support'
          when :conflict
            topics << 'relationships/conflict'
          end
        end

        topics.uniq
      end
    end
  end
end
