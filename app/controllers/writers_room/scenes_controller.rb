module WritersRoom
  class ScenesController < ApplicationController
    before_action :set_project
    before_action :set_scene, only: [:show, :edit, :update, :destroy, :run]

    def new
      @scene = @project.scenes.build
      @characters = @project.characters
    end

    def create
      @scene = @project.scenes.build(scene_params)
      apply_scene_template(@scene, params[:scene_template])

      if @scene.save
        redirect_to project_scene_path(@project, @scene), notice: "Scene created successfully."
      else
        @characters = @project.characters
        render :new, status: :unprocessable_entity
      end
    end

    def show
    end

    def edit
      @characters = @project.characters
    end

    def update
      if @scene.update(scene_params)
        redirect_to project_scene_path(@project, @scene), notice: "Scene updated."
      else
        @characters = @project.characters
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      @scene.destroy
      redirect_to board_project_path(@project), notice: "Scene deleted."
    end

    def run
      SceneExecutionJob.perform_later(@scene.id, streaming: true)
      redirect_to project_scene_stage_path(@project, @scene),
                  notice: "Scene execution started! The stage is live."
    end

    private

    def set_project
      @project = Project.find(params[:project_id])
    end

    def set_scene
      @scene = @project.scenes.find(params[:id])
    end

    def scene_params
      params.require(:scene).permit(:name, :description, :setup, character_ids: [])
    end

    SCENE_TEMPLATES = {
      'dialog' => {
        description: 'A conversation between two characters.',
        setup: 'Two characters meet and discuss something important. The scene should focus on natural dialog, revealing personality through speech patterns and reactions.'
      },
      'confrontation' => {
        description: 'A conflict between characters with opposing goals.',
        setup: 'Tension is high. Characters with opposing goals face each other. The scene should escalate through disagreement, with each character pushing back against the other.'
      },
      'revelation' => {
        description: 'A secret is revealed that changes the dynamic.',
        setup: 'One character knows something the others do not. The scene builds toward a revelation that shifts the power dynamic or emotional landscape.'
      },
      'action' => {
        description: 'A fast-paced sequence with urgency.',
        setup: 'Events are moving quickly. Characters must act and react under pressure. Keep dialog short and urgent — there is no time for long speeches.'
      },
      'intimate' => {
        description: 'An emotional, vulnerable moment between characters.',
        setup: 'A quiet moment between characters who trust each other. The scene should be emotionally honest, with characters revealing their inner thoughts and fears.'
      },
      'investigation' => {
        description: 'Characters searching for the truth.',
        setup: 'Characters are piecing together clues or questioning each other. The scene should involve probing questions, partial answers, and growing suspicion.'
      },
      'negotiation' => {
        description: 'Characters bargaining to reach an agreement.',
        setup: 'Two or more characters with competing interests attempt to reach a deal. The scene should involve offers, counteroffers, and strategic concessions.'
      }
    }.freeze

    def apply_scene_template(scene, template_key)
      return if template_key.blank?
      template = SCENE_TEMPLATES[template_key]
      return unless template
      scene.description ||= template[:description]
      scene.setup ||= template[:setup]
    end
  end
end
