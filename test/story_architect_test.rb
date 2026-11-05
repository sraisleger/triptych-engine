require "test_helper"

class StoryArchitectTest < Minitest::Test
  StubStorySpec = Struct.new(:raw_content, :open_questions, :answered_questions,
    :conversation_history, :questions_answered, :questions_total,
    :completion_pct, :ready_to_generate, keyword_init: true) do
    def ready_to_generate?; self[:ready_to_generate]; end
    def add_message(role, content, metadata: {}); end
    def record_answer(id, question, answer); end
    def update!(opts); end
  end

  def setup
    @spec = StubStorySpec.new(
      raw_content: "# My Story\n\n## Premise\nA hero saves the world.",
      open_questions: [
        { 'id' => 1, 'text' => 'What is the hero\'s name?', 'answered' => false },
        { 'id' => 2, 'text' => 'What is the villain\'s motivation?', 'answered' => false }
      ],
      answered_questions: [],
      conversation_history: [],
      questions_answered: 0,
      questions_total: 2,
      completion_pct: 0,
      ready_to_generate: false
    )
  end

  def test_init
    architect = WritersRoom::StoryArchitect.new(@spec)
    assert_equal @spec, architect.story_spec
    assert_equal [], architect.errors
  end

  def test_ready_to_generate_false_initially
    architect = WritersRoom::StoryArchitect.new(@spec)
    refute architect.ready_to_generate?
  end

  def test_ready_to_generate_true_when_spec_says_so
    @spec.ready_to_generate = true
    architect = WritersRoom::StoryArchitect.new(@spec)
    assert architect.ready_to_generate?
  end

  def test_ready_to_generate_true_when_last_response_has_tag
    @spec.conversation_history = [
      { 'role' => 'user', 'content' => 'Yes go ahead' },
      { 'role' => 'assistant', 'content' => 'I have enough to start building. [READY_TO_GENERATE]' }
    ]
    architect = WritersRoom::StoryArchitect.new(@spec)
    assert architect.ready_to_generate?
  end

  def test_extract_question_text
    architect = WritersRoom::StoryArchitect.new(@spec)
    content = "Great spec! What is the hero's name? [QUESTION_ID: 1]"
    result = architect.send(:extract_question_text, content)
    assert_match(/hero's name/, result)
  end

  def test_next_question_id
    architect = WritersRoom::StoryArchitect.new(@spec)
    assert_equal 1, architect.send(:next_question_id)
    @spec.answered_questions = [{ 'id' => 1, 'question' => 'Name?', 'answer' => 'Bob' }]
    assert_equal 2, architect.send(:next_question_id)
  end

  def test_build_system_prompt_includes_spec_content
    architect = WritersRoom::StoryArchitect.new(@spec)
    prompt = architect.send(:build_system_prompt)
    assert_match(/My Story/, prompt)
    assert_match(/hero saves the world/, prompt)
    assert_match(/story architect/, prompt)
  end

  def test_build_system_prompt_includes_open_questions
    architect = WritersRoom::StoryArchitect.new(@spec)
    prompt = architect.send(:build_system_prompt)
    assert_match(/hero's name/, prompt)
    assert_match(/villain's motivation/, prompt)
  end
end
