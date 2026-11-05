module WritersRoom
  class SpecsController < ApplicationController
    before_action :set_spec, only: [:show, :chat, :generate, :destroy]

    def index
      @specs = StorySpec.includes(:project).order(updated_at: :desc)
    end

    def new
      @spec = StorySpec.new
    end

    def create
      raw_content = extract_raw_content
      if raw_content.blank?
        flash.now[:alert] = "Please upload a file or paste spec content."
        @spec = StorySpec.new
        render :new, status: :unprocessable_entity and return
      end

      analyzer = SpecAnalyzer.new(raw_content)
      analysis = analyzer.analyze
      title = infer_title(raw_content)

      project = Project.new(name: title, account: @current_account, status: 'active')
      unless project.save
        flash.now[:alert] = "Could not create project: #{project.errors.full_messages.join(', ')}"
        @spec = StorySpec.new
        render :new, status: :unprocessable_entity and return
      end

      @spec = project.story_specs.build(
        title:           title,
        raw_content:     raw_content,
        parsed_sections: analysis[:sections],
        open_questions:  analysis[:open_questions],
        questions_total: analysis[:open_questions].length,
        status:          'analyzing'
      )

      unless @spec.save
        project.destroy
        flash.now[:alert] = "Could not save spec: #{@spec.errors.full_messages.join(', ')}"
        render :new, status: :unprocessable_entity and return
      end

      StorySpecOpeningJob.perform_later(@spec.id)
      redirect_to spec_path(@spec), notice: "Spec uploaded! The Architect is reading it now…"
    end

    def show
      @project = @spec.project

      respond_to do |format|
        format.html
        format.json do
          opening = @spec.conversation_history.find { |m| m['role'] == 'assistant' }
          render json: {
            status:          @spec.status,
            opening_message: opening&.dig('content'),
            progress:        @spec.completion_pct
          }
        end
      end
    end

    def chat
      user_message = params[:message].to_s.strip
      if user_message.blank?
        render json: { error: 'Message cannot be blank' }, status: :unprocessable_entity and return
      end

      architect = StoryArchitect.new(@spec)
      response  = architect.reply(user_message)

      @spec.update!(status: 'chatting') if @spec.status == 'analyzing'

      render json: {
        message:            response,
        ready_to_generate:  architect.ready_to_generate?,
        progress:           @spec.completion_pct,
        questions_answered: @spec.questions_answered,
        questions_total:    @spec.questions_total
      }
    rescue => e
      Rails.logger.error "SpecsController#chat error: #{e.message}"
      render json: { error: "An error occurred: #{e.message}" }, status: :internal_server_error
    end

    def generate
      unless @spec.status.in?(%w[chatting analyzing])
        redirect_to spec_path(@spec), alert: "Spec is not ready for generation." and return
      end

      generator = ContentGenerator.new(@spec)
      if generator.generate!
        redirect_to project_path(@spec.project),
                    notice: "Story generated! #{generator.generated[:characters].length} characters and #{generator.generated[:scenes].length} scenes are ready."
      else
        redirect_to spec_path(@spec),
                    alert: "Generation encountered issues: #{generator.errors.join('; ')}"
      end
    end

    def destroy
      project = @spec.project
      @spec.destroy
      redirect_to project_path(project), notice: "Spec deleted."
    end

    private

    def set_spec
      @spec = StorySpec.find(params[:id])
    end

    def extract_raw_content
      if params[:spec_file].present?
        params[:spec_file].read
      elsif params[:spec_content].present?
        params[:spec_content]
      end
    end

    def infer_title(raw_content)
      match = raw_content.match(/^#\s+(.+)/)
      match ? match[1].strip.truncate(120) : "Untitled Spec #{Time.current.strftime('%Y-%m-%d')}"
    end
  end
end
