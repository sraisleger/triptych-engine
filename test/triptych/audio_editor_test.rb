# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../../lib", __dir__)

require "minitest/autorun"
require "active_support/all"
require "triptych"
require "tmpdir"
require "digest"

Triptych::SchemaBridge.boot_in_memory_sqlite!

class AudioEditorTest < Minitest::Test
  AE = Triptych::AudioEditor

  def setup
    skip "ffmpeg unavailable" unless system("ffmpeg", "-version", out: File::NULL, err: File::NULL)

    Obj.delete_all
    @dir = Dir.mktmpdir("audio_editor_test")
    AE.root = @dir
    @a = make_source("tone-a", 440)
    @b = make_source("tone-b", 880)
  end

  def teardown
    AE.root = nil
    FileUtils.rm_rf(@dir) if @dir
  end

  def make_source(name, freq, secs: 4)
    path = File.join(@dir, "#{name}.wav")
    system("ffmpeg", "-y", "-loglevel", "error", "-f", "lavfi", "-i", "sine=frequency=#{freq}:duration=#{secs}", path)
    AE::Source.create!(name: name, frmt: "wav", status: "ready",
                       data: { "file_path" => "#{name}.wav", "duration_sec" => secs.to_f, "origin" => "upload", "markers" => [] })
  end

  def clip(src, a, b)
    AE::Clip.create!(parent_id: src.id, name: "#{src.name} #{a}-#{b}", data: { "in_sec" => a, "out_sec" => b })
  end

  def run_render(outputs, format: "wav")
    r = AE::Render.create!(name: "t", status: "queued", data: { "audio_format" => format, "outputs" => outputs })
    AE::Renderer.new(r).run!
    r.reload
  end

  def duration_of(source_id)
    AE::Source.find(source_id).duration_sec.to_f
  end

  def test_cut_creates_new_file_and_leaves_original_untouched
    before = Digest::SHA256.file(@a.absolute_path).hexdigest
    r = run_render(AE::Plan.from_clips([clip(@a, 1.0, 2.5)]))

    assert_equal "done", r.status, r.error
    out = AE::Source.find(r.results.first["source_id"])
    assert_in_delta 1.5, out.duration_sec, 0.1
    assert_equal "render", out.origin
    refute_equal @a.absolute_path, out.absolute_path
    assert_equal before, Digest::SHA256.file(@a.absolute_path).hexdigest
  end

  def test_stitch_hard_join_and_crossfade_lengths
    seq = AE::Sequence.create!(name: "s", data: { "items" => [] })
    seq.items = [{ "clip_id" => clip(@a, 0, 2).id }, { "clip_id" => clip(@b, 1, 3).id }]
    seq.save!

    hard = run_render(AE::Plan.from_sequence(seq))
    assert_equal "done", hard.status, hard.error
    assert_in_delta 4.0, duration_of(hard.results.first["source_id"]), 0.1

    seq.crossfade_sec = 0.5
    xf = run_render(AE::Plan.from_sequence(seq))
    assert_equal "done", xf.status, xf.error
    assert_in_delta 3.5, duration_of(xf.results.first["source_id"]), 0.1
  end

  def test_split_renders_one_file_per_clip_and_never_reuses_a_filename
    clips = [clip(@a, 0, 1), clip(@a, 1, 2), clip(@a, 2, 4)]
    r1 = run_render(AE::Plan.from_clips(clips))
    r2 = run_render(AE::Plan.from_clips(clips))

    assert_equal 3, r1.results.size
    paths = (r1.results + r2.results).map { |x| AE::Source.find(x["source_id"]).file_path }
    assert_equal 6, paths.uniq.size
    assert Dir[File.join(@dir, "**/*.part")].empty?
  end

  def test_missing_source_file_fails_without_raising
    File.delete(@a.absolute_path)
    r = run_render(AE::Plan.from_clips([clip(@a, 0, 1)]))
    assert_equal "failed", r.status
    assert_match(/missing/, r.error)
  end

  def test_markers_are_sanitised_and_sorted
    @a.markers = [{ "t" => "2.5" }, { "t" => -1 }, { "t" => 99 }, { "t" => 1, "label" => "x" * 100 }, { "t" => "nope" }]
    assert_equal [1.0, 2.5], @a.markers.map { |m| m["t"] }
    assert_equal 60, @a.markers.first["label"].size
  end

  def test_sequence_drops_unknown_clips_and_clamps_values
    c = clip(@a, 0, 1)
    seq = AE::Sequence.create!(name: "s", data: {})
    seq.items = [{ "clip_id" => c.id, "gain_db" => 99, "fade_in" => -3 }, { "clip_id" => "ghost" }]
    assert_equal 1, seq.items.size
    assert_equal 12.0, seq.items.first["gain_db"]
    assert_equal 0.0, seq.items.first["fade_in"]
  end

  def test_clip_validation
    refute AE::Clip.new(parent_id: @a.id, name: "bad", data: { "in_sec" => 2, "out_sec" => 1 }).valid?
    refute AE::Clip.new(parent_id: @a.id, name: "bad", data: { "in_sec" => 0, "out_sec" => 99 }).valid?
  end

  def test_disk_guard_refuses_oversized_renders
    assert_raises(AE::DiskGuard::InsufficientSpace) { AE::DiskGuard.ensure_room!(10**15, @dir) }
  end

  def test_probe_rejects_non_audio
    junk = File.join(@dir, "junk.mp3")
    File.write(junk, "not audio")
    assert_nil AE::Probe.call(junk)
  end
end
