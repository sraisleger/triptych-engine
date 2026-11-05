module WritersRoom
  class SceneReplaysController < ApplicationController
    before_action :set_project
    before_action :set_scene

    def show
      @events = fetch_subtext_events
    end

    private

    def set_project
      @project = Project.find(params[:project_id])
    end

    def set_scene
      @scene = @project.scenes.find(params[:scene_id])
    end

    def fetch_subtext_events
      agent_ids = @scene.characters.map do |char|
        char.respond_to?(:subtext_agent_id) ? char.subtext_agent_id : nil
      end.compact
      return [] if agent_ids.empty?

      Subtext::Events::SubtextEvent
        .where(aggregate_id: agent_ids.map(&:to_s))
        .order(:sequence, :created_at)
    rescue StandardError => e
      Rails.logger.warn("Failed to fetch subtext events: #{e.message}")
      []
    end
  end
end
