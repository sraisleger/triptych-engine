module WritersRoom
  class SceneExecutionChannel < ApplicationCable::Channel
    def subscribed
      scene = Scene.find_by(id: params[:scene_id])
      if scene
        stream_from "writers_room:scene:#{scene.id}"
        stream_from "writers_room:scene:#{scene.id}:phase"
      else
        reject
      end
    end

    def unsubscribed
    end

    def pause
      scene = Scene.find_by(id: params[:scene_id])
      return unless scene
      scene.update!(status: 'paused')
      ActionCable.server.broadcast("writers_room:scene:#{scene.id}", { type: 'status', status: 'paused' })
    end

    def resume
      scene = Scene.find_by(id: params[:scene_id])
      return unless scene
      scene.update!(status: 'running')
      ActionCable.server.broadcast("writers_room:scene:#{scene.id}", { type: 'status', status: 'running' })
    end

    def stop
      scene = Scene.find_by(id: params[:scene_id])
      return unless scene
      scene.update!(status: 'completed')
      ActionCable.server.broadcast("writers_room:scene:#{scene.id}", { type: 'status', status: 'completed' })
    end

    def self.broadcast_phase_change(scene, phase, variation = nil)
      payload = {
        type: 'phase_change',
        phase: phase,
        timestamp: Time.current.iso8601
      }
      payload[:variation_switch] = variation if variation
      ActionCable.server.broadcast("writers_room:scene:#{scene.id}:phase", payload)
    end
  end
end
