module WritersRoom
  class CharactersController < ApplicationController
    before_action :set_project
    before_action :set_character, only: [:show, :edit, :update, :destroy]

    def new
      @character = @project.characters.build
    end

    def create
      @character = @project.characters.build(character_params)
      if @character.save
        redirect_to project_character_path(@project, @character), notice: "Character created successfully."
      else
        render :new, status: :unprocessable_entity
      end
    end

    def show
    end

    def edit
    end

    def update
      if @character.update(character_params)
        handle_model_override
        redirect_to project_character_path(@project, @character), notice: "Character updated."
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      @character.destroy
      redirect_to cast_project_path(@project), notice: "Character deleted."
    end

    private

    def set_project
      @project = Project.find(params[:project_id])
    end

    def set_character
      @character = @project.characters.find(params[:id])
    end

    def character_params
      params.require(:character).permit(
        :name, :description, :archetype, :voice_style, :system_prompt,
        personality: {}, llm_config: {}
      )
    end

    def handle_model_override
      model = params[:character_model]
      config = @character.llm_config || {}
      if model.present?
        config['model'] = model
      else
        config.delete('model')
      end
      @character.update_column(:llm_config, config)
    end
  end
end
