module WritersRoom
  class StorySpecOpeningJob < ApplicationJob
    queue_as :default

    retry_on StandardError, wait: 30.seconds, attempts: 2

    def perform(story_spec_id)
      story_spec = StorySpec.find(story_spec_id)
      return if story_spec.conversation_history.present?

      architect = StoryArchitect.new(story_spec)
      architect.open_session

      story_spec.update!(status: 'chatting') if story_spec.status == 'analyzing'
    rescue ActiveRecord::RecordNotFound
      Rails.logger.warn "StorySpecOpeningJob: StorySpec #{story_spec_id} not found"
    rescue => e
      Rails.logger.error "StorySpecOpeningJob error: #{e.message}"
      story_spec&.update!(status: 'analyzing') if story_spec&.status == 'chatting'
      raise e
    end
  end
end
