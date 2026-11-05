module WritersRoom
  class SubtextState < ApplicationRecord
    belongs_to :project
    belongs_to :character
    validates :subtext_agent_id, presence: true, uniqueness: true

    def snapshot!(engine)
      agent = engine.get_agent(subtext_agent_id)
      return unless agent
      update!(
        dimension_state: agent.profile_state,
        effective_state: agent.effective_state || {},
        event_stream_cursor: engine.event_cursor_for(subtext_agent_id)
      )
    end

    def restore!(engine)
      agent = engine.get_or_create_agent(character)
      agent.effective_state = effective_state if effective_state.present?
      agent
    end
  end
end
