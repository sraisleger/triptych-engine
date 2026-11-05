module WritersRoom
  class DashboardController < ApplicationController
    def index
      @active_scenes = Scene.where(status: %w[running paused]).order(updated_at: :desc)
      @active_specs  = StorySpec.where(status: %w[analyzing chatting generating]).order(updated_at: :desc).limit(5)
      @failed_scenes = Scene.where(status: 'failed').order(updated_at: :desc).limit(5)
      @unreviewed    = Scene.where(status: 'completed').where(generated: true).order(completed_at: :desc).limit(5)
      @recent_projects = Project.where(account: @current_account).order(updated_at: :desc).limit(6)
      @recent_events = recent_narrative_events
    end

    private

    def recent_narrative_events
      return [] unless defined?(Subtext::Events::EventStore)
      Subtext::Events::EventStore.recent(limit: 8)
    rescue
      []
    end
  end
end
