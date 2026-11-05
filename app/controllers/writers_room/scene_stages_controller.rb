module WritersRoom
  class SceneStagesController < ApplicationController
    before_action :set_project
    before_action :set_scene

    def show
    end

    private

    def set_project
      @project = Project.find(params[:project_id])
    end

    def set_scene
      @scene = @project.scenes.find(params[:scene_id])
    end
  end
end
