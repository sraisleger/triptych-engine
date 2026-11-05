require "test_helper"

class SubtextServicesTest < Minitest::Test
  # Smoke tests for the 6 subtext/* service classes inside WritersRoom.
  # These are thin wrappers around Subtext internals — Subtext's own test suite
  # covers the heavy lifting. We just verify construction and key method contracts.

  def test_behavior_stack_manager_init
    mgr = WritersRoom::SubtextBehaviorEngine::BehaviorStackManager.new
    assert_equal({}, mgr.stacks)
    refute mgr.i18n_loaded
  end

  def test_behavior_stack_manager_phase_paths
    paths = WritersRoom::SubtextBehaviorEngine::BehaviorStackManager::PHASE_PATHS
    assert_equal 6, paths.size
    assert_includes paths.keys, :opening
    assert_includes paths.keys, :climax
    assert_includes paths.keys, :resolution
  end

  def test_behavior_stack_manager_archetype_short_names
    names = WritersRoom::SubtextBehaviorEngine::BehaviorStackManager::ARCHETYPE_SHORT_NAMES
    assert_equal 'prot', names['protagonist']
    assert_equal 'antag', names['antagonist']
    assert_equal 8, names.size
  end

  def test_behavior_stack_manager_get_stack
    mgr = WritersRoom::SubtextBehaviorEngine::BehaviorStackManager.new
    stack = mgr.get_stack(:opening, 'protagonist')
    refute_nil stack
    assert_kind_of Subtext::Layers::BehaviorStack, stack
  end

  def test_dialog_turn_engine_init
    engine = stub_engine
    dte = WritersRoom::SubtextBehaviorEngine::DialogTurnEngine.new(engine)
    assert_same engine, dte.engine
  end

  def test_dialog_turn_engine_single_character_returns_first
    engine = stub_engine
    dte = WritersRoom::SubtextBehaviorEngine::DialogTurnEngine.new(engine)
    char = stub_character(id: 1, narrative_role: 'protagonist')
    result = dte.select_speaker([char], { phase: 'opening', dialog_history: [] })
    assert_same char, result
  end

  def test_interaction_hierarchy_init
    workspace = Subtext::Workspace.new("test_wr")
    ih = WritersRoom::SubtextBehaviorEngine::InteractionHierarchy.new(workspace)
    assert_equal({}, ih.scene_interactions)
    assert_nil ih.ecosystem_interaction
  end

  def test_interaction_hierarchy_start_project
    workspace = Subtext::Workspace.new("test_wr")
    ih = WritersRoom::SubtextBehaviorEngine::InteractionHierarchy.new(workspace)
    eco = ih.start_project!
    refute_nil eco
    assert_same eco, ih.ecosystem_interaction
  end

  def test_narrative_event_trigger_init
    engine = stub_engine
    trigger = WritersRoom::SubtextBehaviorEngine::NarrativeEventTrigger.new(engine)
    assert_equal [], trigger.fired_events
  end

  def test_narrative_event_trigger_thresholds
    thresholds = WritersRoom::SubtextBehaviorEngine::NarrativeEventTrigger::THRESHOLDS
    assert_equal 5, thresholds.size
    assert_includes thresholds.keys, :betrayal
    assert_includes thresholds.keys, :epiphany
    assert_includes thresholds.keys, :reconciliation
  end

  def test_prompt_enhancer_init
    mgr = WritersRoom::SubtextBehaviorEngine::BehaviorStackManager.new
    enhancer = WritersRoom::SubtextBehaviorEngine::PromptEnhancer.new(mgr)
    assert_same mgr, enhancer.stack_manager
  end

  def test_prompt_enhancer_returns_base_when_no_context
    mgr = WritersRoom::SubtextBehaviorEngine::BehaviorStackManager.new
    enhancer = WritersRoom::SubtextBehaviorEngine::PromptEnhancer.new(mgr)
    character = stub_character(id: 1, narrative_role: 'protagonist')
    agent = stub_agent
    result = enhancer.enhance(character, agent, "Base prompt", {
      phase: :opening, scene_name: "Test", turn: 1, dialog_history: []
    })
    assert_equal "Base prompt", result
  end

  def test_memory_bridge_init
    engine = stub_engine
    bridge = WritersRoom::SubtextBehaviorEngine::MemoryBridge.new(engine)
    assert_same engine, bridge.engine
  end

  private

  def stub_engine
    engine = Object.new
    engine.define_singleton_method(:get_agent) { |id| nil }
    engine.define_singleton_method(:interaction_hierarchy) { nil }
    engine
  end

  def stub_character(id: 1, narrative_role: 'sidekick')
    char = Object.new
    char.define_singleton_method(:id) { id }
    char.define_singleton_method(:subtext_agent_id) { "character-#{id}" }
    char.define_singleton_method(:narrative_role) { narrative_role }
    char.define_singleton_method(:name) { "Char#{id}" }
    char
  end

  def stub_agent
    agent = Object.new
    agent.define_singleton_method(:effective_state) { {} }
    agent.define_singleton_method(:profile) { nil }
    agent.define_singleton_method(:id) { "test-agent" }
    agent
  end
end
