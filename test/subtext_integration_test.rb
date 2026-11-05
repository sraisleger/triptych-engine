require "test_helper"

# Integration tests for Subtext bug fixes (F2, F3, F4) and key contracts.
# These verify the actual behavior changes, not just method existence.
class SubtextIntegrationTest < Minitest::Test
  # ── F2: Checkpoint time format ──────────────────────────────────────

  def test_checkpoint_times_are_fractional_not_strings
    hierarchy = WritersRoom::SubtextBehaviorEngine::InteractionHierarchy.new(nil)
    phases = %w[opening rising_action midpoint climax falling_action resolution]

    # Intercept TemporalInteraction.new to capture checkpoint args
    captured = nil
    original_new = Subtext::Interactions::TemporalInteraction.method(:new)
    Subtext::Interactions::TemporalInteraction.stub(:new, ->(*args, **kwargs) {
      captured = kwargs[:checkpoints]
      original_new.call(*args, **kwargs)
    }) do
      hierarchy.start_scene!(1, [], phases)
    end

    refute_nil captured
    assert_equal 6, captured.size
    captured.each do |cp|
      assert_kind_of Float, cp[:time]
      assert cp[:time] > 0.0 && cp[:time] <= 1.0, "time #{cp[:time]} should be in (0.0, 1.0]"
    end
    # First checkpoint should be 1/6, last should be 1.0
    assert_in_delta 1.0 / 6, captured.first[:time]
    assert_in_delta 1.0, captured.last[:time]
  end

  # ── F3: CuffRule objects respond to violated_by? ───────────────────

  def test_cuff_rule_responds_to_violated_by
    rule = WritersRoom::CuffRule.new("value:Courage", "Upholds: Courage", 'value', 'Courage')
    assert_respond_to rule, :violated_by?
  end

  def test_cuff_rule_value_violated_by_high_cynicism
    rule = WritersRoom::CuffRule.new("value:Courage", "Upholds: Courage", 'value', 'Courage')
    assert rule.violated_by?({ cynicism: 8.5 })
    refute rule.violated_by?({ cynicism: 3.0 })
  end

  def test_cuff_rule_belief_violated_by_low_trust
    rule = WritersRoom::CuffRule.new("belief:Trust", "Believes: Trust", 'belief', 'Trust')
    assert rule.violated_by?({ trust: 1.0 })
    refute rule.violated_by?({ trust: 5.0 })
  end

  def test_cuff_rule_boundary_violated_by_high_anxiety
    rule = WritersRoom::CuffRule.new("boundary:No violence", "Won't cross: No violence", 'boundary', 'No violence')
    assert rule.violated_by?({ anxiety: 9.5 })
    refute rule.violated_by?({ anxiety: 4.0 })
  end

  def test_cuff_rule_unknown_kind_never_violated
    rule = WritersRoom::CuffRule.new("unknown:Foo", "Unknown", 'unknown', 'Foo')
    refute rule.violated_by?({ cynicism: 10.0, trust: 0.0, anxiety: 10.0 })
  end

  # ── F4: process_with_subtext captures before_state before sync ──────

  def test_process_with_subtext_captures_before_state_before_sync
    # We verify the code path by checking that record_evolution receives
    # different from/to values. We use a mock profile to track calls.
    mock_profile = MockProfileForEvolution.new(
      { "cynicism" => 3.0, "hope" => 7.0, "last_updated" => "2026-01-01" }
    )
    mock_character = MockCharacterForEvolution.new(mock_profile)
    mock_agent = MockAgentForEvolution.new({ cynicism: 8.0, hope: 2.0 })
    mock_scene = MockSceneForEvolution.new("Test Scene")
    mock_engine = MockEngineForEvolution.new(mock_agent)

    evolution = WritersRoom::CharacterProfile::EvolutionEngine.new(mock_profile)
    evolution.process_scene_experience(mock_character, mock_scene, {}, subtext_engine: mock_engine)

    # record_evolution should have been called with from != to
    assert mock_profile.evolution_recorded, "record_evolution should have been called"
    refute_equal mock_profile.evolution_from, mock_profile.evolution_to,
      "before_state and after_state should differ (F4 fix)"
    # from should be the pre-sync state
    assert_equal 3.0, mock_profile.evolution_from["cynicism"]
    # to should be the post-sync state
    assert_equal 8.0, mock_profile.evolution_to["cynicism"]
  end

  # ── Fallback resilience (T14 from punchlist) ───────────────────────

  def test_engine_with_no_characters_does_not_crash
    project = StubProject.new(subtext_workspace_name: "test_wr", characters: [])
    engine = WritersRoom::SubtextBehaviorEngine.new(project)
    engine.activate!(load_i18n: false)
    assert engine.active?
    assert_equal({}, engine.agents)
  end

  def test_select_speaker_with_empty_array_returns_nil_when_active
    project = StubProject.new(subtext_workspace_name: "test_wr", characters: [])
    engine = WritersRoom::SubtextBehaviorEngine.new(project)
    engine.activate!(load_i18n: false)
    assert_nil engine.select_speaker([], { phase: 'opening' })
  end

  def test_enhance_prompt_returns_base_when_no_agent
    project = StubProject.new(subtext_workspace_name: "test_wr", characters: [])
    engine = WritersRoom::SubtextBehaviorEngine.new(project)
    engine.activate!(load_i18n: false)
    char = StubCharacter.new(
      id: 99, name: "Ghost", subtext_agent_id: "character-99",
      narrative_role: 'protagonist', psychological_metrics: {},
      profile: nil, content_rating: :pg13, subtext_state: nil
    )
    result = engine.enhance_prompt(char, "Base prompt", { phase: 'opening' })
    assert_equal "Base prompt", result
  end

  def test_scene_should_end_false_with_no_participants
    project = StubProject.new(subtext_workspace_name: "test_wr", characters: [])
    engine = WritersRoom::SubtextBehaviorEngine.new(project)
    engine.activate!(load_i18n: false)
    scene = StubScene.new(id: 1, name: "Empty", characters: [], current_phase: "opening")
    refute engine.scene_should_end?(scene, 5)
  end

  # ── Stub classes ───────────────────────────────────────────────────

  StubProject = Struct.new(:subtext_workspace_name, :characters, keyword_init: true)
  StubCharacter = Struct.new(:id, :name, :subtext_agent_id, :narrative_role,
    :psychological_metrics, :profile, :content_rating, :subtext_state,
    keyword_init: true)
  StubScene = Struct.new(:id, :name, :characters, :current_phase, keyword_init: true)

  # Mocks for F4 test — track evolution recording
  class MockProfileForEvolution
    attr_accessor :psychological_state, :evolution_recorded,
                  :evolution_from, :evolution_to, :arc_type, :arc_progress

    def initialize(psychological_state)
      @psychological_state = psychological_state
      @evolution_recorded = false
      @arc_type = 'redemption'
      @arc_progress = 0.5
    end

    def sync_from_subtext!(state)
      @psychological_state = state.transform_keys(&:to_s)
    end

    def record_evolution(change_type:, from:, to:, trigger:)
      @evolution_recorded = true
      @evolution_from = from
      @evolution_to = to
    end

    def update_arc_progress(progress)
      @arc_progress = progress
    end
  end

  class MockCharacterForEvolution
    attr_reader :profile, :subtext_agent_id
    def initialize(profile); @profile = profile; @subtext_agent_id = "agent-1"; end
  end

  class MockAgentForEvolution
    attr_reader :id, :effective_state
    def initialize(state); @id = "agent-1"; @effective_state = state; end
  end

  class MockSceneForEvolution
    attr_reader :name
    def initialize(name); @name = name; end
  end

  class MockEngineForEvolution
    attr_reader :agent
    def initialize(agent); @agent = agent; end
    def get_agent(id); @agent; end
    def active?; true; end
  end
end
