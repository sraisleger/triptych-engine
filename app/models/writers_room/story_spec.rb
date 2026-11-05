module WritersRoom
  class StorySpec < ApplicationRecord
    belongs_to :project

    attribute :parsed_sections,      :json, default: {}
    attribute :open_questions,       :json, default: []
    attribute :answered_questions,   :json, default: []
    attribute :conversation_history, :json, default: []
    attribute :generated_entities,   :json, default: {}

    STATUSES = %w[analyzing chatting generating completed].freeze
    validates :status, inclusion: { in: STATUSES }
    validates :title, presence: true

    # Append a message to conversation history
    def add_message(role, content, metadata: {})
      entry = {
        'role'      => role,
        'content'   => content,
        'timestamp' => Time.current.iso8601
      }.merge(metadata.stringify_keys)

      self.conversation_history = (conversation_history || []) + [entry]
      save!
    end

    # Record an answered question
    def record_answer(question_id, question_text, answer)
      entry = {
        'id'       => question_id,
        'question' => question_text,
        'answer'   => answer,
        'answered_at' => Time.current.iso8601
      }
      self.answered_questions = (answered_questions || []) + [entry]
      self.questions_answered = answered_questions.length
      save!
    end

    def user_messages
      (conversation_history || []).select { |m| m['role'] == 'user' }
    end

    def assistant_messages
      (conversation_history || []).select { |m| m['role'] == 'assistant' }
    end

    def completion_pct
      return 0 if questions_total.to_i.zero?
      ((questions_answered.to_f / questions_total) * 100).round
    end

    def ready_to_generate?
      status == 'chatting' && completion_pct >= 60
    end

    def chatting?
      status == 'chatting'
    end

    def generating?
      status == 'generating'
    end

    def completed?
      status == 'completed'
    end
  end
end
