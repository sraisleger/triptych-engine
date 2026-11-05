module WritersRoom
  module Engines
    module Triptych
      class VariationResolver
        PHASE_VARIATION_PREFERENCE = {
          opening: %w[acappella stripped instrumental],
          rising_action: %w[stripped full],
          midpoint: %w[full],
          climax: %w[full drumbass],
          falling_action: %w[instrumental stripped],
          resolution: %w[stripped instrumental acappella]
        }.freeze

        PHASE_MOOD_PREFERENCE = {
          opening: %w[intimate dreamy],
          rising_action: %w[energetic],
          midpoint: %w[energetic bright],
          climax: %w[aggressive energetic],
          falling_action: %w[bright peaceful],
          resolution: %w[peaceful intimate dreamy]
        }.freeze

        attr_reader :manifest_parser

        def initialize(manifest_parser)
          @manifest_parser = manifest_parser
        end

        def resolve_variation_for_phase(phase)
          preferred_tags = PHASE_VARIATION_PREFERENCE[phase.to_sym] || ['full']
          preferred_moods = PHASE_MOOD_PREFERENCE[phase.to_sym] || []

          variations = @manifest_parser.variations

          preferred_tags.each do |tag|
            match = variations.find { |v| v[:style_tags]&.include?(tag) }
            return match[:id] if match
          end

          preferred_moods.each do |mood|
            match = variations.find { |v| v[:mood_descriptors]&.include?(mood) }
            return match[:id] if match
          end

          @manifest_parser.active_variation_id || variations.first&.dig(:id)
        end

        def variation_for_section(section)
          phase = SectionPhaseMapper.new.phase_for_section(section[:type])
          resolve_variation_for_phase(phase)
        end

        def variation_switch_message(phase, variation_id)
          {
            type: 'variation_switch',
            phase: phase.to_s,
            variation_id: variation_id,
            timestamp: Time.now.iso8601
          }
        end

        def phase_to_variation_map
          phases = %i[opening rising_action midpoint climax falling_action resolution]
          phases.map do |phase|
            [phase, resolve_variation_for_phase(phase)]
          end.to_h
        end

        def gains_for_variation(variation_id)
          variation = @manifest_parser.variation_by_id(variation_id)
          return {} unless variation
          variation[:gains] || {}
        end

        def full_variation_for_phase(phase)
          vid = resolve_variation_for_phase(phase)
          variation = @manifest_parser.variation_by_id(vid)
          return nil unless variation
          {
            id: variation[:id],
            name: variation[:name],
            gains: variation[:gains] || {},
            style_tags: variation[:style_tags] || [],
            mood_descriptors: variation[:mood_descriptors] || [],
            phase: phase.to_s
          }
        end
      end
    end
  end
end
