# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../../lib", __dir__)

require "minitest/autorun"
require "active_support/all"
require "triptych"
require "tmpdir"
require "fileutils"

class PlaylistWaveformTest < Minitest::Test
  def ffmpeg_available?
    system("ffmpeg", "-version", out: File::NULL, err: File::NULL)
  end

  def test_generates_and_caches_waveform_png
    skip "ffmpeg unavailable" unless ffmpeg_available?

    Dir.mktmpdir do |dir|
      audio = File.join(dir, "tone.mp3")
      cache_dir = File.join(dir, "waveforms")
      system(
        "ffmpeg", "-y", "-loglevel", "error",
        "-f", "lavfi", "-i", "sine=frequency=440:duration=1",
        audio, out: File::NULL, err: File::NULL
      )
      assert File.file?(audio)

      waveform = Triptych::Playlists::Waveform.new(
        file_path: audio,
        root: dir,
        cache_dir: cache_dir
      )

      path = waveform.call
      assert path
      assert File.file?(path)
      assert_equal ".png", File.extname(path)
      assert_equal path, waveform.call
    end
  end

  def test_missing_audio_returns_nil
    Dir.mktmpdir do |dir|
      waveform = Triptych::Playlists::Waveform.new(
        file_path: File.join(dir, "missing.mp3"),
        root: dir,
        cache_dir: File.join(dir, "waveforms")
      )
      assert_nil waveform.call
    end
  end
end
