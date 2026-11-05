module WritersRoom
  module Engines
    module Triptych
      class AudioNarrativeBridge
        attr_reader :manifest_parser, :section_phase_mapper, :variation_resolver,
                    :scene, :current_section, :current_phase, :current_variation

        def initialize(manifest_path_or_hash, scene: nil)
          @manifest_parser = ManifestParser.new(manifest_path_or_hash)
          @section_phase_mapper = SectionPhaseMapper.new
          @variation_resolver = VariationResolver.new(@manifest_parser)
          @scene = scene
          @current_section = nil
          @current_phase = nil
          @current_variation = @manifest_parser.active_variation_id
          @listeners = []
        end

        def manifest
          @manifest_parser
        end

        def on_phase_change(&block)
          @listeners << block
        end

        def handle_section_change(section_index)
          section = @manifest_parser.section_at(section_index)
          return nil unless section

          @current_section = section
          new_phase = @section_phase_mapper.phase_for_section(section[:type])

          phase_changed = new_phase != @current_phase
          old_phase = @current_phase
          @current_phase = new_phase

          narrative_event = @section_phase_mapper.section_to_narrative_event(section)

          result = {
            section: section,
            phase: new_phase,
            phase_changed: phase_changed,
            old_phase: old_phase,
            narrative_event: narrative_event,
            energy: @section_phase_mapper.section_energy(section)
          }

          if phase_changed
            variation_id = @variation_resolver.resolve_variation_for_phase(new_phase)
            @current_variation = variation_id
            result[:variation_switch] = @variation_resolver.variation_switch_message(new_phase, variation_id)
            result[:variation] = @variation_resolver.full_variation_for_phase(new_phase)

            @listeners.each do |listener|
              listener.call(new_phase, old_phase, variation_id)
            end
          end

          result
        end

        def handle_time_update(time)
          section = @manifest_parser.section_at_time(time)
          return nil unless section
          return nil if @current_section && section[:index] == @current_section[:index]

          handle_section_change(section[:index])
        end

        def handle_phase_change(new_phase)
          return if new_phase.to_sym == @current_phase

          old_phase = @current_phase
          @current_phase = new_phase.to_sym

          variation_id = @variation_resolver.resolve_variation_for_phase(new_phase)
          @current_variation = variation_id

          result = {
            phase: new_phase.to_sym,
            old_phase: old_phase,
            variation_switch: @variation_resolver.variation_switch_message(new_phase, variation_id),
            variation: @variation_resolver.full_variation_for_phase(new_phase)
          }

          @listeners.each do |listener|
            listener.call(new_phase.to_sym, old_phase, variation_id)
          end

          result
        end

        def broadcast_phase_change
          return nil unless @current_phase
          @variation_resolver.variation_switch_message(@current_phase, @current_variation)
        end

        def phase_variation_map
          @variation_resolver.phase_to_variation_map
        end

        def state
          {
            track_id: @manifest_parser.track_id,
            current_section: @current_section&.dig(:index),
            current_phase: @current_phase,
            current_variation: @current_variation,
            section_count: @manifest_parser.section_count,
            variation_count: @manifest_parser.variation_count
          }
        end

        def reset!
          @current_section = nil
          @current_phase = nil
          @current_variation = @manifest_parser.active_variation_id
        end
      end
    end
  end
end
