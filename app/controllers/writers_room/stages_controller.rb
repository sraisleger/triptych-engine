module WritersRoom
  class StagesController < ApplicationController
    def show
      @active_scenes  = Scene.where(status: %w[running paused]).order(updated_at: :desc)
      @queued_scenes  = Scene.where(status: 'draft').order(created_at: :desc).limit(10)
      @recent_done    = Scene.where(status: 'completed').order(updated_at: :desc).limit(10)
      @total_cost     = @active_scenes.sum(:cost).to_f
      @total_calls    = @active_scenes.sum(:llm_calls).to_i rescue 0
    end

    def session
      @scene = Scene.find(params[:scene_id])
      @project = @scene.project
    end

    def start
      scene = Scene.find(params[:scene_id])
      SceneExecutionJob.perform_later(scene.id, streaming: true)
      redirect_to stage_session_path(scene_id: scene.id),
      notice: "Scene execution started."
    end

    def stop
      scene = Scene.find(params[:scene_id])
      scene.update!(status: 'paused')
      redirect_to stage_session_path(scene_id: scene.id),
      notice: "Scene paused."
    end
  end
end
