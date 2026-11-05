require "test_helper"

class SubtextBehaviorEngineTest < Minitest::Test
  # Tests that SubtextBehaviorEngine can be constructed and its public
  # method contracts work with stub objects. No Rails/DB needed.

  StubProject = Struct.new(:subtext_workspace_name, :characters, keyword_init: true)
  StubCharacter = Struct.new(:id, :name, :subtext_agent_id, :narrative_role,
    :psychological_metrics, :profile, :content_rating, :subtext_state,
    keyword_init: true)
  StubScene = Struct.new(:id, :name, :characters, :current_phase, keyword_init: true)

  def setup
    @project = StubProject.new(
      subtext_workspace_name: "test_wr",
      characters: []
    )
  end

  def test_init
    engine = WritersRoom::SubtextBehaviorEngine.new(@project)
    assert_equal @project, engine.project
    assert_equal({}, engine.agents)
    refute engine.active?
  end

  def test_active_false_by_default
    engine = WritersRoom::SubtextBehaviorEngine.new(@project)
    refute engine.active?
  end

  def test_select_speaker_returns_first_when_inactive
    engine = WritersRoom::SubtextBehaviorEngine.new(@project)
    chars = [stub_char(1), stub_char(2)]
    result = engine.select_speaker(chars, { phase: 'opening' })
    assert_equal chars.first, result
  end

  def test_check_narrative_events_empty_when_inactive
    engine = WritersRoom::SubtextBehaviorEngine.new(@project)
    char = stub_char(1)
    assert_equal [], engine.check_narrative_events(char, "Hello", {})
  end

  def test_enhance_prompt_returns_base_when_inactive
    engine = WritersRoom::SubtextBehaviorEngine.new(@project)
    char = stub_char(1)
    result = engine.enhance_prompt(char, "Base prompt", {})
    assert_equal "Base prompt", result
  end

  def test_scene_should_end_false_when_inactive
    engine = WritersRoom::SubtextBehaviorEngine.new(@project)
    scene = StubScene.new(id: 1, name: "Test", characters: [], current_phase: "opening")
    refute engine.scene_should_end?(scene, 5)
  end

  def test_get_agent_returns_nil_for_unknown
    engine = WritersRoom::SubtextBehaviorEngine.new(@project)
    assert_nil engine.get_agent("character-999")
  end

  def test_event_cursor_for_unknown_returns_empty_hash
    engine = WritersRoom::SubtextBehaviorEngine.new(@project)
    assert_equal({}, engine.event_cursor_for("unknown"))
  end

  private

  def stub_char(id)
    StubCharacter.new(
      id: id, name: "Char#{id}", subtext_agent_id: "character-#{id}",
      narrative_role: 'protagonist', psychological_metrics: {},
      profile: nil, content_rating: :pg13, subtext_state: nil
    )
  end
end
