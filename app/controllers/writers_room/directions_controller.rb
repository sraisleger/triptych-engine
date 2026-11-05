module WritersRoom
  class DirectionsController < ApplicationController
    before_action :set_project
    before_action :set_character

    def show
      @controls        = WritersRoom::Directable.registry.controls
      @presets         = WritersRoom::Directable.presets
      @current_controls = @character.directable_controls || {}
      @current_preset  = @character.directable_preset
    end

    def update
      if params[:preset].present?
        @character.apply_directable_preset(params[:preset])
        redirect_to project_character_direction_path(@project, @character),
                    notice: "Applied #{params[:preset]} preset"
      elsif params[:controls].present?
        @character.directable_controls = parse_controls(params[:controls])
        @character.directable_preset = nil

        if @character.save
          redirect_to project_character_direction_path(@project, @character),
                      notice: "Controls updated successfully"
        else
          redirect_to project_character_direction_path(@project, @character),
                      alert: "Failed to update controls"
        end
      else
        redirect_to project_character_direction_path(@project, @character),
                    alert: "No controls specified"
      end
    end

    def destroy
      @character.directable_controls = {}
      @character.directable_preset = nil
      @character.save

      redirect_to project_character_direction_path(@project, @character),
                  notice: "Controls reset to defaults"
    end

    private

    def set_project
      @project = Project.find(params[:project_id])
    end

    def set_character
      @character = @project.characters.find(params[:character_id])
    end

    def parse_controls(controls_params)
      result = {}
      controls_params.each do |name, value|
        next if value.blank?
        result[name] = value.to_f if value.to_s =~ /^-?\d+(\.\d+)?$/
      end
      result
    end
  end
end
