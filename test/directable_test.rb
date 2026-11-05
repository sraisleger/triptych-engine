require "test_helper"

class DirectableTest < Minitest::Test
  def setup
    @registry = WritersRoom::Directable.registry
    @builder = WritersRoom::Directable.builder
  end

  def test_registry_loads_controls_from_yaml
    assert @registry.controls.any?
    assert @registry.controls.size >= 30
  end

  def test_registry_has_language_controls
    assert @registry.get("MetaphorDensity")
    assert @registry.get("Alliteration")
    assert @registry.get("Neologism")
  end

  def test_registry_has_cognitive_controls
    assert @registry.get("Certainty")
    assert @registry.get("Tangentiality")
    assert @registry.get("SocraticMethod")
  end

  def test_registry_has_emotional_controls
    assert @registry.get("Cynicism")
    assert @registry.get("Enthusiasm")
    assert @registry.get("Empathy")
    assert @registry.get("Gravitas")
  end

  def test_registry_has_experimental_controls
    assert @registry.get("Recursion")
    assert @registry.get("Absurdism")
    assert @registry.get("Apophenia")
  end

  def test_control_has_correct_attributes
    ctrl = @registry.get("Cynicism")
    assert_equal "Cynicism", ctrl.name
    assert_equal :dial, ctrl.type
    assert_equal (0..10), ctrl.scale
    assert_includes ctrl.tags, :emotion
    assert ctrl.range_anchors.any?
  end

  def test_bipolar_control_scale
    ctrl = @registry.get("Certainty")
    assert_equal :bipolar, ctrl.type
    assert_equal (-1.0..1.0), ctrl.scale
  end

  def test_categorical_control
    ctrl = @registry.get("GenreShift")
    assert_equal :categorical, ctrl.type
    assert ctrl.range_anchors.key?(:noir)
    assert ctrl.range_anchors.key?(:haiku)
  end

  def test_control_to_prompt_fragment
    ctrl = @registry.get("Cynicism")
    fragment = ctrl.to_prompt_fragment(7)
    assert_match(/CONTROL: Cynicism = 7/, fragment)
    assert_match(/skeptical/, fragment)
  end

  def test_builder_is_prompt_builder
    assert @builder.respond_to?(:build)
    assert @builder.respond_to?(:prompt)
    assert @builder.respond_to?(:with)
  end

  def test_builder_with_prompt_only
    result = @builder.prompt("You are a character.").build
    assert_equal "You are a character.", result
  end

  def test_builder_with_control
    result = @builder
      .prompt("Base prompt.")
      .with("Cynicism", 8)
      .build
    assert_match(/Base prompt/, result)
    assert_match(/CONTROL: Cynicism = 8/, result)
    assert_match(/PERFORMANCE CONTROLS/, result)
  end

  def test_builder_unknown_control_raises
    assert_raises(RuntimeError) do
      @builder.prompt("test").with("NonExistent", 5)
    end
  end

  def test_presets_exist
    presets = WritersRoom::Directable.presets
    assert presets.is_a?(Hash)
    assert presets.any?
  end

  def test_presets_have_names
    WritersRoom::Directable.presets.each do |key, preset|
      assert preset.respond_to?(:name)
      assert preset.respond_to?(:description)
      assert preset.respond_to?(:control_values)
    end
  end

  def test_preset_apply_to_builder
    preset = WritersRoom::Directable.presets[:detective]
    builder = WritersRoom::Directable.builder
    result = preset.apply_to(builder).prompt("Test").build
    assert_match(/CONTROL: Cynicism = 6/, result)
    assert_match(/CONTROL: Certainty = 0.3/, result)
  end

  def test_find_by_tag
    emotion_controls = @registry.find_by_tag(:emotion)
    assert emotion_controls.key?("Cynicism")
    assert emotion_controls.key?("Enthusiasm")
  end

  def test_all_tags
    tags = @registry.all_tags
    assert_includes tags, :emotion
    assert_includes tags, :language
    assert_includes tags, :experimental
  end
end
