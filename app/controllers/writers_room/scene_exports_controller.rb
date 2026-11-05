module WritersRoom
  class SceneExportsController < ApplicationController
    before_action :set_project
    before_action :set_scene

    def show
      @publications = fetch_publications
    end

    def create
      format = params[:format]&.to_sym || :markdown

      if params[:publish_to_blish] == '1'
        publish_to_blish
      else
        download_transcript(format)
      end
    end

    private

    def set_project
      @project = Project.find(params[:project_id])
    end

    def set_scene
      @scene = @project.scenes.find(params[:scene_id])
    end

    def fetch_publications
      return [] unless defined?(Blish::Publication)
      Blish::Publication.where(namespace: 'writers_room',
                               publishable_type: 'WritersRoom::Scene',
                               publishable_id: @scene.id).order(created_at: :desc)
    rescue StandardError => e
      Rails.logger.warn("Failed to fetch publications: #{e.message}")
      []
    end

    def download_transcript(format)
      exporter = TranscriptExporter.new(@scene, format: format)
      content  = exporter.export

      send_data content,
                filename: exporter.filename,
                type: content_type_for(format),
                disposition: 'attachment'
    rescue => e
      redirect_to project_scene_export_path(@project, @scene),
                  alert: "Export failed: #{e.message}"
    end

    def publish_to_blish
      book_slug = params[:book_slug] || @project.name.parameterize
      page_title = params[:page_title] || @scene.name

      @scene.publish_to_blish(
        book_slug: book_slug,
        book_title: "#{@project.name} - Transcripts",
        page_title: page_title,
        body: @scene.transcript
      )
      redirect_to project_scene_export_path(@project, @scene),
                  notice: "Published to Writebook: #{book_slug}/#{page_title}"
    rescue => e
      redirect_to project_scene_export_path(@project, @scene),
                  alert: "Publish failed: #{e.message}"
    end

    def content_type_for(format)
      case format.to_sym
      when :markdown then 'text/markdown'
      when :html     then 'text/html'
      when :plain    then 'text/plain'
      when :json     then 'application/json'
      else 'text/plain'
      end
    end
  end
end
