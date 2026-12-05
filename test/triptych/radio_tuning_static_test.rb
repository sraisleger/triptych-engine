# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../../lib", __dir__)

require "minitest/autorun"
require "active_support/all"
require "triptych"
require "tempfile"
require "tmpdir"

class RadioTuningStaticTest < Minitest::Test
  def with_env(value)
    old = ENV["TRIPTYCH_RADIO_STATIC_PATH"]
    ENV["TRIPTYCH_RADIO_STATIC_PATH"] = value
    yield
  ensure
    ENV["TRIPTYCH_RADIO_STATIC_PATH"] = old
  end

  def test_env_file_wins
    Tempfile.create(["static", ".mp3"]) do |file|
      with_env(file.path) do
        assert_equal file.path, Triptych::Radio::TuningStatic.path
      end
    end
  end

  def test_env_directory_uses_first_audio_file
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, "b.mp3"), "b")
      File.write(File.join(dir, "a.mp3"), "a")
      with_env(dir) do
        assert_equal File.join(dir, "a.mp3"), Triptych::Radio::TuningStatic.path
      end
    end
  end

  def test_missing_env_falls_through_to_other_candidates
    with_env("/definitely/not/here.mp3") do
      refute_equal "/definitely/not/here.mp3", Triptych::Radio::TuningStatic.path
    end
  end
end
