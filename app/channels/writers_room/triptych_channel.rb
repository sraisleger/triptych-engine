module WritersRoom
  class TriptychChannel < ApplicationCable::Channel
    def subscribed
      stream_from "writers_room:triptych:#{params[:track_id] || 'default'}"
      stream_from "writers_room:triptych:phase_changes"
    end

    def unsubscribed
    end

    def request_variation(data)
      track_id = data['track_id']
      phase = data['phase']
      return unless track_id && phase

      bridge = WritersRoom::Engines::Triptych::AudioNarrativeBridge.new(
        manifest_path_for(track_id)
      )
      variation = bridge.variation_resolver.full_variation_for_phase(phase)

      ActionCable.server.broadcast(
        "writers_room:triptych:#{track_id}",
        type: 'variation_switch',
        phase: phase,
        variation: variation,
        timestamp: Time.current.iso8601
      )
    end

    def section_change(data)
      track_id = data['track_id']
      section_index = data['section_index']
      return unless track_id && section_index

      bridge = WritersRoom::Engines::Triptych::AudioNarrativeBridge.new(
        manifest_path_for(track_id)
      )
      result = bridge.handle_section_change(section_index)

      return unless result

      ActionCable.server.broadcast(
        "writers_room:triptych:#{track_id}",
        type: 'section_change',
        section: result[:section],
        phase: result[:phase],
        phase_changed: result[:phase_changed],
        narrative_event: result[:narrative_event],
        variation_switch: result[:variation_switch],
        timestamp: Time.current.iso8601
      )

      if result[:phase_changed]
        ActionCable.server.broadcast(
          'writers_room:triptych:phase_changes',
          type: 'phase_change',
          track_id: track_id,
          phase: result[:phase],
          old_phase: result[:old_phase],
          variation: result[:variation],
          timestamp: Time.current.iso8601
        )
      end
    end

    private

    def manifest_path_for(track_id)
      path = Rails.root.join('.prj', 'triptych-player', 'manifest.json')
      File.exist?(path) ? path.to_s : {}
    end
  end
end
