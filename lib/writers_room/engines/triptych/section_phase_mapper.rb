module WritersRoom
  module Engines
    module Triptych
      class SectionPhaseMapper
        SECTION_TO_PHASE = {
          'intro' => :opening,
          'verse' => :rising_action,
          'chorus' => :midpoint,
          'bridge' => :falling_action,
          'outro' => :resolution
        }.freeze

        PHASE_TO_SECTION = SECTION_TO_PHASE.invert.freeze

        EXTENDED_MAPPING = {
          'pre-verse' => :rising_action,
          'pre-chorus' => :rising_action,
          'hook' => :midpoint,
          'solo' => :climax,
          'breakdown' => :falling_action,
          'drop' => :climax,
          'refrain' => :midpoint,
          'interlude' => :falling_action
        }.freeze

        def phase_for_section(section_type)
          type_str = section_type.to_s
          SECTION_TO_PHASE[type_str] || EXTENDED_MAPPING[type_str] || :rising_action
        end

        def section_for_phase(phase)
          PHASE_TO_SECTION[phase.to_sym]
        end

        def phase_for_section_index(index, sections)
          return :opening if sections.nil? || sections.empty?
          section = sections.find { |s| s[:index] == index }
          return :opening unless section
          phase_for_section(section[:type])
        end

        def section_energy(section)
          return 0.5 unless section
          energy = section[:energy]
          return 0.5 if energy.nil?
          energy.to_f
        end

        def section_to_narrative_event(section)
          {
            plot_point: phase_for_section(section[:type]),
            emotion_shift: { type: :tension, intensity: (section_energy(section) * 10).to_i },
            clock_source: :triptych,
            section_index: section[:index],
            section_type: section[:type],
            section_label: section[:label]
          }
        end

        def all_mappings
          SECTION_TO_PHASE.merge(EXTENDED_MAPPING)
        end

        def phase_sequence_for_sections(sections)
          return [] if sections.nil? || sections.empty?
          sections.map { |s| phase_for_section(s[:type]) }
        end
      end
    end
  end
end
