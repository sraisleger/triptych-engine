module WritersRoom
  class PsychesController < ApplicationController
    before_action :set_project
    before_action :set_character

    def show
      @profile = @character.character_profile
    end

    private

    def set_project
      @project = Project.find(params[:project_id])
    end

    def set_character
      @character = @project.characters.find(params[:character_id])
    end
  end
end
