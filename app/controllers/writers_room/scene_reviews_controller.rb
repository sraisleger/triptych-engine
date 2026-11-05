module WritersRoom
  class SceneReviewsController < ApplicationController
    before_action :set_project
    before_action :set_scene
    before_action :set_review, only: [:show]

    def index
      @reviews = @scene.reviews.order(created_at: :desc) rescue []
    end

    def create
      mode = params[:mode] || 'review'
      editor = WritersRoom::Editor.new(project: @project)

      if mode == 'edit'
        result = editor.edit_scene(@scene, @scene.transcript)
      else
        result = editor.review_scene(@scene, @scene.transcript)
      end

      model_used = result.is_a?(Hash) ? (result[:model] || 'unknown') : 'unknown'
      @review = @scene.reviews.create(
        mode: mode,
        result: result,
        model_used: model_used
      )

      redirect_to project_scene_review_path(@project, @scene, @review),
                  notice: "Editorial #{mode} complete."
    rescue => e
      redirect_to project_scene_path(@project, @scene),
                  alert: "Editor error: #{e.message}"
    end

    def show
    end

    private

    def set_project
      @project = Project.find(params[:project_id])
    end

    def set_scene
      @scene = @project.scenes.find(params[:scene_id])
    end

    def set_review
      @review = @scene.reviews.find(params[:id])
    end
  end
end
