require "test_helper"

class CharacterNarrativeRepresentationTest < Minitest::Test
  StubProfile = Struct.new(:psychological_state, keyword_init: true)
  StubCharacter = Struct.new(:name, :archetype, :voice_style, :profile, keyword_init: true)

  def setup
    @profile = StubProfile.new(psychological_state: {
      'cynicism' => 5.0, 'anxiety' => 5.0, 'hope' => 5.0,
      'trust' => 5.0, 'confidence' => 5.0, 'exhaustion' => 5.0,
      'emotional_openness' => 5.0
    })
    @character = StubCharacter.new(
      name: "Hero", archetype: "protagonist",
      voice_style: "formal", profile: @profile
    )
  end

  def test_initialize_with_character
    rep = WritersRoom::Representations::CharacterNarrativeRepresentation.new(@character)
    assert_equal "Hero", rep.instance_variable_get(:@character_name)
    assert_equal "protagonist", rep.instance_variable_get(:@archetype)
    assert_equal "formal", rep.instance_variable_get(:@voice_style)
  end

  def test_speak_returns_dialogue_hash
    rep = WritersRoom::Representations::CharacterNarrativeRepresentation.new(@character)
    result = rep.speak("Hello there", style: :casual)
    assert_equal :dialogue, result[:type]
    assert_equal "Hero", result[:character]
    assert_equal "Hello there", result[:content]
    assert_equal :casual, result[:style]
    assert_equal "protagonist", result[:archetype]
  end

  def test_think_returns_monologue_hash
    rep = WritersRoom::Representations::CharacterNarrativeRepresentation.new(@character)
    result = rep.think("I wonder what they're up to")
    assert_equal :internal_monologue, result[:type]
    assert_equal "Hero", result[:character]
    assert_equal "protagonist", result[:archetype]
  end

  def test_act_returns_action_hash
    rep = WritersRoom::Representations::CharacterNarrativeRepresentation.new(@character)
    result = rep.act("draws a sword")
    assert_equal :action, result[:type]
    assert_equal "Hero", result[:character]
    assert result[:intensity] > 0
  end

  def test_to_prompt_section
    rep = WritersRoom::Representations::CharacterNarrativeRepresentation.new(@character)
    section = rep.to_prompt_section
    assert_match(/Character: Hero/, section)
    assert_match(/Archetype: protagonist/, section)
    assert_match(/Voice: formal/, section)
  end

  def test_psychological_state_modulates_voice
    @profile.psychological_state['anxiety'] = 9.0
    rep = WritersRoom::Representations::CharacterNarrativeRepresentation.new(@character)
    modulation = rep.instance_variable_get(:@voice_modulation)
    assert_equal :high, modulation[:anxiety]
  end

  def test_high_cynicism_adds_cynicism_modulation
    @profile.psychological_state['cynicism'] = 8.5
    rep = WritersRoom::Representations::CharacterNarrativeRepresentation.new(@character)
    modulation = rep.instance_variable_get(:@voice_modulation)
    assert_equal :high, modulation[:cynicism]
  end

  def test_low_hope_adds_despair
    @profile.psychological_state['hope'] = 2.0
    rep = WritersRoom::Representations::CharacterNarrativeRepresentation.new(@character)
    modulation = rep.instance_variable_get(:@voice_modulation)
    assert_equal :high, modulation[:despair]
  end

  def test_no_profile_skips_psychological_state
    character = StubCharacter.new(name: "Ghost", archetype: nil, voice_style: nil, profile: nil)
    rep = WritersRoom::Representations::CharacterNarrativeRepresentation.new(character)
    assert_equal({}, rep.instance_variable_get(:@voice_modulation))
  end
end
