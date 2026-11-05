module WritersRoom
  class ProjectsController < ApplicationController
    before_action :set_project, only: [:show, :edit, :update, :destroy, :cast, :board, :structure, :publications, :activity]

    def index
      @projects = Project.where(account: @current_account).order(updated_at: :desc)
    end

    def show
      @characters  = @project.characters
      @scenes      = @project.scenes.order(created_at: :desc)
      @story_spec  = @project.story_specs.order(updated_at: :desc).first
      @storyform   = @project.storyform
    end

    def new
      @project = Project.new
      @storyforms = Storyform.all
    end

    def create
      @project = Project.new(project_params)
      @project.account = @current_account

      if @project.save
        redirect_to project_path(@project), notice: "Project created successfully."
      else
        @storyforms = Storyform.all
        render :new, status: :unprocessable_entity
      end
    end

    def edit
      @storyforms = Storyform.all
    end

    def update
      if @project.update(project_params)
        redirect_to project_path(@project), notice: "Project updated."
      else
        @storyforms = Storyform.all
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      @project.destroy
      redirect_to projects_path, notice: "Project deleted."
    end

    def cast
      @characters = @project.characters
    end

    def board
      @scenes = @project.scenes.order(created_at: :desc)
      @scenes_by_status = Scene.statuses.keys.each_with_object({}) do |status, hash|
        hash[status] = @scenes.select { |s| s.status == status }
      end
    end

    def structure
      @storyform = @project.storyform
    end

    def publications
      @publications = Blish::Publication.where(namespace: 'writers_room')
                                         .order(created_at: :desc)
                                         .limit(50)
    rescue StandardError => e
      Rails.logger.warn("Failed to fetch publications: #{e.message}")
      @publications = []
    end

    def activity
      @scenes = @project.scenes.order(created_at: :desc)
    end

    private

    def set_project
      @project = Project.find(params[:id])
    end

    def project_params
      params.require(:project).permit(:name, :description, :storyform_id, :status, settings: {})
    end
  end
end
