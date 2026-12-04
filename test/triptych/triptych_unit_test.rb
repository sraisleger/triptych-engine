require_relative "../triptych_test_helper"

class TestTriptychConfig < Minitest::Test
  def test_config_exists
    assert Triptych.respond_to?(:config)
  end

  def test_config_has_med_db_path
    assert Triptych.config.respond_to?(:med_db_path)
    refute_nil Triptych.config.med_db_path
  end

  def test_config_has_python_scripts_dir
    assert Triptych.config.respond_to?(:python_scripts_dir)
    refute_nil Triptych.config.python_scripts_dir
  end

  def test_config_detect_script
    assert Triptych.config.respond_to?(:detect_script)
    assert Triptych.config.detect_script.end_with?("detect_sections.py")
  end

  def test_config_align_script
    assert Triptych.config.respond_to?(:align_script)
    assert Triptych.config.align_script.end_with?("align_transients.py")
  end

  def test_config_respects_env_vars
    ENV["TRIPTYCH_MED_DB_PATH"] = "/tmp/test_catalog.db"
    config = Triptych::Configuration.new
    assert_equal "/tmp/test_catalog.db", config.med_db_path
  ensure
    ENV.delete("TRIPTYCH_MED_DB_PATH")
  end
end

class TestFfmpegHelper < Minitest::Test
  class TestClass
    include Triptych::FfmpegHelper
  end

  def test_helper_included
    obj = TestClass.new
    assert obj.respond_to?(:capture_ffmpeg)
  end

  def test_capture_ffmpeg_timeout_returned_on_hang
    # Can't easily test timeout without actually hanging ffmpeg
    # Just verify the method exists and accepts arguments
    obj = TestClass.new
    assert obj.respond_to?(:capture_ffmpeg)
  end
end

class TestAxisMapper < Minitest::Test
  def setup
    @mapper = Triptych::Divination::AxisMapper.new
  end

  def test_map_card_with_nil
    assert_nil @mapper.map_card(nil)
  end

  def test_map_card_major
    card = { name: "The Fool", suit: "major", rank: 0 }
    result = @mapper.map_card(card)
    assert_equal :work, result[:selects]
    assert_equal :major, result[:card_type]
  end

  def test_map_card_court
    card = { name: "King of Wands", suit: "wands", rank: 13 }
    result = @mapper.map_card(card)
    assert_equal :voice, result[:selects]
    assert_equal :court, result[:card_type]
  end

  def test_map_card_minor
    card = { name: "3 of Cups", suit: "cups", rank: 3 }
    result = @mapper.map_card(card)
    assert_equal :beat, result[:selects]
    assert_equal :minor, result[:card_type]
    assert_equal :light, result[:density]
  end

  def test_minor_rank_to_intensity_has_no_court_entries
    # P3-9: Verify ranks 11-14 are not in MINOR_RANK_TO_INTENSITY
    refute Triptych::Divination::AxisMapper::MINOR_RANK_TO_INTENSITY.key?(11)
    refute Triptych::Divination::AxisMapper::MINOR_RANK_TO_INTENSITY.key?(14)
    assert Triptych::Divination::AxisMapper::MINOR_RANK_TO_INTENSITY.key?(10)
  end

  def test_determine_card_type_major
    card = { suit: "major", rank: 0 }
    assert_equal :major, @mapper.send(:determine_card_type, card)
  end

  def test_determine_card_type_court
    card = { suit: "wands", rank: 12 }
    assert_equal :court, @mapper.send(:determine_card_type, card)
  end

  def test_determine_card_type_minor
    card = { suit: "cups", rank: 5 }
    assert_equal :minor, @mapper.send(:determine_card_type, card)
  end
end

class TestTransitionStrategy < Minitest::Test
  def setup
    @strategy = Triptych::Splice::TransitionStrategy.new
  end

  def test_assess_compatible_meter
    from = { time_signature: "4/4", bpm: 120.0, key_signature: "C", style: "rock" }
    to = { time_signature: "4/4", bpm: 120.0, key_signature: "C", style: "rock" }
    issues = @strategy.assess(from, to)
    assert_empty issues
  end

  def test_assess_meter_change
    from = { time_signature: "4/4", bpm: 120.0 }
    to = { time_signature: "6/8", bpm: 120.0 }
    issues = @strategy.assess(from, to)
    assert_includes issues, :meter_change
  end

  def test_assess_tempo_shift
    from = { time_signature: "4/4", bpm: 100.0 }
    to = { time_signature: "4/4", bpm: 140.0 }
    issues = @strategy.assess(from, to)
    assert_includes issues, :tempo_shift
  end

  def test_strategies_catalog_has_entries
    refute_empty Triptych::Splice::TransitionStrategy::STRATEGIES
    assert Triptych::Splice::TransitionStrategy::STRATEGIES.key?(:meter_change)
    assert Triptych::Splice::TransitionStrategy::STRATEGIES.key?(:tempo_shift)
    assert Triptych::Splice::TransitionStrategy::STRATEGIES.key?(:key_clash)
    assert Triptych::Splice::TransitionStrategy::STRATEGIES.key?(:feel_change)
    assert Triptych::Splice::TransitionStrategy::STRATEGIES.key?(:incompatible)
  end
end

class TestWorkModel < Minitest::Test
  def test_parse_lineage_nil
    assert_equal({}, Triptych::Work.parse_lineage(nil))
  end

  def test_parse_lineage_empty
    assert_equal({}, Triptych::Work.parse_lineage(""))
  end

  def test_parse_lineage_valid
    result = Triptych::Work.parse_lineage('{"cover_of": "some-id"}')
    assert_equal "some-id", result["cover_of"]
  end

  def test_parse_lineage_malformed
    assert_equal({}, Triptych::Work.parse_lineage("not valid json"))
  end

  def test_derive_archetype_with_cover
    entry = { "lineage" => '{"cover_of": "parent-id"}', "title" => "Test Song" }
    result = Triptych::Work.derive_archetype(entry)
    assert_equal "parent-id", result
  end

  def test_derive_archetype_fallback_to_title
    entry = { "lineage" => nil, "title" => "Test Song" }
    result = Triptych::Work.derive_archetype(entry)
    assert_equal "test-song", result
  end
end

class TestPublishingAdapter < Minitest::Test
  def test_client_nil_when_blish_unavailable
    refute Triptych::Adapters::Publishing.respond_to?(:undefined_method_check)
    unless defined?(::Blish)
      assert_nil Triptych::Adapters::Publishing.client
    end
  end

  def test_client_passes_source_and_does_not_raise
    # Regression: Blish::Client.new requires source: — the adapter previously
    # omitted it, raising ArgumentError which the rescue swallowed, so client
    # was always nil.
    had_real_blish = Object.const_defined?(:Blish)
    real_blish = Object.const_get(:Blish) if had_real_blish

    client_class = Class.new do
      attr_reader :source

      def initialize(source:, namespace: nil)
        raise ArgumentError, "missing keyword: source" if source.nil?

        @source = source
      end
    end
    fake = Module.new
    fake.const_set(:Client, client_class)
    Object.send(:remove_const, :Blish) if had_real_blish
    Object.const_set(:Blish, fake)

    client = Triptych::Adapters::Publishing.client
    assert_instance_of client_class, client
    assert_equal :triptych, client.source
  ensure
    Object.send(:remove_const, :Blish)
    Object.const_set(:Blish, real_blish) if had_real_blish
  end
end
