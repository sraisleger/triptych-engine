require "test_helper"

class SceneDirectorTest < Minitest::Test
  StubProject = Struct.new(:description, keyword_init: true)
  StubCharacter = Struct.new(:id, :name, :archetype, :system_prompt, :profile,
    :voice_style, :llm_config, :subtext_agent_id, :narrative_role,
    :configured_model, keyword_init: true) do
    def narrative_representation
      Subtext::Representations::Base.new(self)
    end
  end
  StubScene = Struct.new(:id, :name, :setup, :location, :status, :characters,
    :project, :project_id, :current_phase, :max_turns, keyword_init: true)

  def setup
    @project = StubProject.new(description: "Epic fantasy adventure")
    @hero = StubCharacter.new(id: 1, name: "Hero", archetype: "protagonist",
      system_prompt: "You are a brave hero.", narrative_role: "protagonist",
      configured_model: "test-model", subtext_agent_id: "character-1")
    @mentor = StubCharacter.new(id: 2, name: "Mentor", archetype: "guardian",
      system_prompt: "You are a wise mentor.", narrative_role: "guardian",
      configured_model: "test-model", subtext_agent_id: "character-2")
    @scene = StubScene.new(id: 1, name: "Test Scene", setup: "A meeting",
      location: "Library", status: "draft", characters: [@hero, @mentor],
      project: @project, project_id: 1, current_phase: "opening", max_turns: 10)
  end

  def test_init_with_scene
    director = WritersRoom::SceneDirector.new(@scene)
    assert_equal @scene, director.scene
    assert_empty director.errors
    assert_equal [], director.transcript
  end

  def test_validate_scene_minimum_characters
    @scene.characters = [@hero]
    director = WritersRoom::SceneDirector.new(@scene)
    result = director.send(:validate_scene)
    refute result
    assert_includes director.errors, "Scene must have at least 2 characters"
  end

  def test_validate_scene_missing_system_prompt
    @hero.system_prompt = nil
    director = WritersRoom::SceneDirector.new(@scene)
    result = director.send(:validate_scene)
    refute result
    assert_includes director.errors, "All characters must have a system prompt configured"
  end

  def test_validate_scene_passes
    director = WritersRoom::SceneDirector.new(@scene)
    assert director.send(:validate_scene)
    assert_empty director.errors
  end

  def test_build_initial_context_includes_setup
    director = WritersRoom::SceneDirector.new(@scene)
    context = director.send(:build_initial_context)
    assert context.any? { |msg| msg[:content].include?("A meeting") }
  end

  def test_build_initial_context_includes_project_description
    director = WritersRoom::SceneDirector.new(@scene)
    context = director.send(:build_initial_context)
    assert context.any? { |msg| msg[:content].include?("Epic fantasy adventure") }
  end

  def test_should_end_scene_ending_phrases
    director = WritersRoom::SceneDirector.new(@scene)
    assert director.send(:should_end_scene?, "Goodbye, my friend.", 5)
    assert director.send(:should_end_scene?, "The hero walks away.", 5)
    assert director.send(:should_end_scene?, "And so the scene ends.", 5)
  end

  def test_should_end_scene_max_turns
    director = WritersRoom::SceneDirector.new(@scene)
    assert director.send(:should_end_scene?, "Regular dialog", 14)
  end

  def test_should_end_scene_continues
    director = WritersRoom::SceneDirector.new(@scene)
    refute director.send(:should_end_scene?, "Hello there.", 3)
  end

  def test_add_dialog
    director = WritersRoom::SceneDirector.new(@scene)
    director.send(:add_dialog, "Hero", "Hello!", character_id: 1)
    assert_equal 1, director.transcript.size
    assert_equal 'dialog', director.transcript.first[:type]
    assert_equal 'Hero', director.transcript.first[:character]
    assert_equal 'Hello!', director.transcript.first[:text]
  end

  def test_add_stage_direction
    director = WritersRoom::SceneDirector.new(@scene)
    director.send(:add_stage_direction, "Scene begins")
    assert_equal 1, director.transcript.size
    assert_equal 'direction', director.transcript.first[:type]
  end

  def test_format_transcript
    director = WritersRoom::SceneDirector.new(@scene)
    director.send(:add_dialog, "Hero", "Hello!")
    director.send(:add_stage_direction, "---")
    transcript = director.send(:format_transcript)
    assert_match(/\*\*Hero:\*\* Hello!/, transcript)
    assert_match(/---/, transcript)
  end

  def test_archetype_guidance
    director = WritersRoom::SceneDirector.new(@scene)
    assert_match(/Drive the scene/, director.send(:archetype_guidance, "protagonist"))
    assert_match(/Create conflict/, director.send(:archetype_guidance, "antagonist"))
    assert_match(/Provide help/, director.send(:archetype_guidance, "guardian"))
    assert_match(/Stay true/, director.send(:archetype_guidance, "unknown"))
  end

  def test_build_character_prompt_with_history
    director = WritersRoom::SceneDirector.new(@scene)
    history = [{ role: 'assistant', content: 'Mentor: Hello', name: 'mentor' }]
    prompt = director.send(:build_character_prompt, @hero, history)
    assert_includes prompt, "mentor just spoke"
    assert_includes prompt, "Hero"
  end

  def test_build_character_prompt_start_of_scene
    director = WritersRoom::SceneDirector.new(@scene)
    prompt = director.send(:build_character_prompt, @hero, [])
    assert_includes prompt, "beginning of the scene"
  end
end
