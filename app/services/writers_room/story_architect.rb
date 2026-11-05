module WritersRoom
  # LLM-powered consultation engine.
  # Drives a conversation to fill gaps in a story spec, then triggers content generation.
  class StoryArchitect
    include LLMKit

    primary_llm  :sonnet
    fallback_llm :gemini_flash
    source_models_from :openrouter

    attr_reader :story_spec, :errors

    def initialize(story_spec)
      @story_spec = story_spec
      @errors     = []
    end

    # Called once after the spec is first uploaded.
    # Analyzes the spec and sends the first greeting + question.
    def open_session
      system_msg = build_system_prompt
      opener     = <<~PROMPT
        You have just received a story spec. Please:
        1. Greet the author warmly (1-2 sentences).
        2. Give a 2-3 sentence summary of what you understand the story to be about.
        3. Identify the single most important gap in the spec and ask ONE focused question about it.
           Prioritise character names/backgrounds, then specific historical anomalies, then signal content.
        4. End with exactly: "[QUESTION_ID: 1]"

        The spec follows:

        #{story_spec.raw_content}
      PROMPT

      response = call_llm(system_msg, opener)
      story_spec.add_message('assistant', response, metadata: { 'phase' => 'opening' })
      response
    rescue => e
      handle_error(e, 'opening session')
    end

    # Called for each user reply during the chat.
    # Records the answer, then generates the next question or a transition to generation.
    def reply(user_message)
      story_spec.add_message('user', user_message)

      # Try to match user message to an unanswered open question
      record_answer_if_applicable(user_message)

      system_msg  = build_system_prompt
      next_prompt = build_continuation_prompt(user_message)

      response = call_llm(system_msg, next_prompt)
      story_spec.add_message('assistant', response,
                             metadata: { 'phase' => 'consultation',
                                         'answers_so_far' => story_spec.questions_answered })
      response
    rescue => e
      handle_error(e, 'generating reply')
    end

    # Returns true if the architect has decided enough context exists to generate.
    def ready_to_generate?
      story_spec.ready_to_generate? || generation_triggered_in_last_response?
    end

    private

    # ───────────────────────────────────────────────────────────── prompts ──

    def build_system_prompt
      answered_summary = story_spec.answered_questions.map do |aq|
        "Q: #{aq['question']}\nA: #{aq['answer']}"
      end.join("\n\n")

      open_summary = story_spec.open_questions.reject { |q| q['answered'] }.map do |q|
        "- [##{q['id']}] #{q['text']}"
      end.join("\n")

      <<~SYSTEM
        You are a master story architect and creative consultant. Your role is to help an author develop their story spec into a fully realized narrative by asking targeted, insightful questions and eventually generating structured story content.

        ## Your Approach
        - Ask ONE question at a time. Never pepper the author with multiple questions.
        - Each question should unlock the most valuable piece of missing information.
        - Be encouraging but direct. Reference specific elements from the spec to show you've read it carefully.
        - When you ask a question, end with exactly: "[QUESTION_ID: N]" where N is the next sequential number.
        - When you feel you have enough information to proceed (typically after 6-10 exchanges), instead of asking another question, say: "I have enough to start building. [READY_TO_GENERATE]"
        - Keep your responses focused. 2-4 paragraphs max unless generating content.

        ## Story Spec Context
        #{story_spec.raw_content.first(3000)}

        ## What Has Been Established So Far
        #{answered_summary.present? ? answered_summary : 'Nothing answered yet — this is the beginning of the consultation.'}

        ## Remaining Open Questions (from the spec itself)
        #{open_summary.present? ? open_summary : 'None extracted — use your judgment to identify gaps.'}

        ## Progress
        #{story_spec.questions_answered} of #{story_spec.questions_total} spec gaps addressed (#{story_spec.completion_pct}%).
      SYSTEM
    end

    def build_continuation_prompt(last_user_message)
      history_text = story_spec.conversation_history.last(10).map do |msg|
        label = msg['role'] == 'user' ? 'Author' : 'You'
        "#{label}: #{msg['content']}"
      end.join("\n\n")

      <<~PROMPT
        ## Recent Conversation
        #{history_text}

        ## Author's Latest Response
        #{last_user_message}

        ---
        The author just answered. Acknowledge their answer briefly (1 sentence), then either:
        (a) Ask the next most important question — end with [QUESTION_ID: #{next_question_id}]
        (b) If you have enough to proceed, say: "I have enough to start building. [READY_TO_GENERATE]"

        Do not repeat questions already answered. Focus on what's still missing.
      PROMPT
    end

    # ──────────────────────────────────────────────────────── LLM helpers ──

    def call_llm(system_prompt, user_prompt)
      model = resolve_llm(:primary) || resolve_llm(:fallback)

      response = RubyLLM.chat(model: model).ask(
        system: system_prompt,
        user:   user_prompt,
        temperature: 0.75
      )

      response.content.strip
    rescue => e
      @errors << e.message
      raise
    end

    # ─────────────────────────────────────────────────── answer tracking ──

    def record_answer_if_applicable(user_message)
      # Find the last assistant message that contained a [QUESTION_ID: N] tag
      last_question_msg = story_spec.conversation_history.reverse.find do |m|
        m['role'] == 'assistant' && m['content'] =~ /\[QUESTION_ID:\s*(\d+)\]/
      end
      return unless last_question_msg

      question_id = $1.to_i
      already_answered = story_spec.answered_questions.any? { |aq| aq['id'] == question_id }
      return if already_answered

      # Extract the question text (sentence before the [QUESTION_ID] tag)
      question_text = extract_question_text(last_question_msg['content'])
      story_spec.record_answer(question_id, question_text, user_message)

      # Mark matching open question as answered (reassign for dirty tracking)
      updated = story_spec.open_questions.map do |q|
        q['id'] == question_id ? q.merge('answered' => true) : q
      end
      story_spec.update!(open_questions: updated) if updated != story_spec.open_questions
    end

    def extract_question_text(content)
      # Get the last sentence/paragraph before [QUESTION_ID: N]
      before_tag = content.split(/\[QUESTION_ID:/i).first.to_s.strip
      sentences  = before_tag.split(/(?<=[.?!])\s+/)
      sentences.last(2).join(' ').strip
    end

    def next_question_id
      (story_spec.answered_questions.length + 1)
    end

    def generation_triggered_in_last_response?
      last = story_spec.conversation_history.reverse.find { |m| m['role'] == 'assistant' }
      last&.dig('content')&.include?('[READY_TO_GENERATE]')
    end

    def handle_error(error, context)
      msg = "StoryArchitect error (#{context}): #{error.message}"
      Rails.logger.error msg
      @errors << msg
      "I encountered an issue while processing your spec. Please try again. (#{error.message})"
    end
  end
end
