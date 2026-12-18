# frozen_string_literal: true

require "test_helper"

class StageSyncTest < ActiveSupport::TestCase
  Timing = Struct.new(:lines, :sections, :duration_ms, keyword_init: true)

  def line(text, start_ms, end_ms) = { "text" => text, "start_ms" => start_ms, "end_ms" => end_ms }

  def row(lines: [], sections: [], dur: 200_000)
    { timing: Timing.new(lines: lines, sections: sections, duration_ms: dur), dur: dur }
  end

  LYRICS = ["I walked into town", "with nothing to lose", "the river ran dry", "and the sun went down", "so I turned around"].freeze

  def lyric_row(scale, offset: 0, dur: 200_000, skip: [])
    lines = LYRICS.each_with_index.reject { |_, i| skip.include?(i) }.map do |text, i|
      s = offset + (i * 30_000 * scale).round
      line(text, s, s + (20_000 * scale).round)
    end
    row(lines: lines, dur: dur)
  end

  test "song keys join variants and file-style titles across albums" do
    k = ->(t) { Triptych::StageSync.key_for_title(t) }
    assert_equal k.("Meantime"), k.("meantime-2")
    assert_equal k.("Meantime"), k.("Meantime-1")
    assert_equal "long-and-dead-end-road", k.("long_and_dead_end_road")
    assert_equal k.("A Long and Dead End Road"), k.("long_and_dead_end_road")
    assert_equal "vacuum-of-your-love", k.("The Vacuum of Your Love")
    assert_equal "next-moves-on-you", k.("Next Move's On You")
  end

  test "lyric lines align versions running at different speeds" do
    ref = lyric_row(1.0, dur: 200_000)
    slow = lyric_row(2.0, offset: 5_000, dur: 400_000)
    method, anchors = Triptych::StageSync.align(ref, slow)
    assert_equal "lyrics", method
    # slow version: line 2 starts at 5s + 60s*... maps to the reference's line 2 start (60s)
    pair = anchors.find { |b, _| b == 5_000 + 120_000 }
    assert_equal [125_000, 60_000], pair
    assert_equal [5_000, 0], anchors.first
    assert_equal [400_000, 200_000], anchors.last
    assert_equal anchors.sort_by(&:first), anchors
  end

  test "a version missing lines still aligns on the lines it has" do
    ref = lyric_row(1.0)
    other = lyric_row(1.1, skip: [1, 3], dur: 220_000)
    method, anchors = Triptych::StageSync.align(ref, other)
    assert_equal "lyrics", method
    assert anchors.size >= 5
  end

  test "too few shared lines fall back to proportional" do
    ref = lyric_row(1.0)
    other = row(lines: [line("completely different words here", 1_000, 5_000)], dur: 100_000)
    method, anchors = Triptych::StageSync.align(ref, other)
    assert_equal "proportional", method
    assert_equal [[0, 0], [100_000, 200_000]], anchors
  end

  test "instrumentals are proportional" do
    method, anchors = Triptych::StageSync.align(row(dur: 228_000), row(dur: 259_000))
    assert_equal "proportional", method
    assert_equal [[0, 0], [259_000, 228_000]], anchors
  end

  test "implausible tempo ratios are rejected" do
    ref = lyric_row(1.0)
    wild = lyric_row(8.0, dur: 1_600_000)
    method, = Triptych::StageSync.align(ref, wild)
    assert_equal "proportional", method
  end

  test "identical section label sequences align when lyrics are missing" do
    secs = lambda do |scale|
      %w[intro verse chorus outro].each_with_index.map { |l, i| { "label" => l, "start_ms" => (i * 40_000 * scale).round, "end_ms" => ((i + 1) * 40_000 * scale).round } }
    end
    method, anchors = Triptych::StageSync.align(row(sections: secs.(1.0), dur: 160_000), row(sections: secs.(1.5), dur: 240_000))
    assert_equal "sections", method
    assert_includes anchors, [60_000, 40_000]
  end

  test "credits_last moves the preview song to the end, after the closing break" do
    slots = [
      { kind: "break", id: "cs", song_key: nil },
      { kind: "item", id: "p", seq: 0, song_key: "meantime" },
      { kind: "item", id: "a", seq: 1, song_key: "a" },
      { kind: "break", id: "b1", song_key: "a" },
      { kind: "item", id: "b", seq: 2, song_key: "b" },
      { kind: "break", id: "end", song_key: "b" }
    ]
    out = Triptych::StageSync.credits_last(slots)
    assert_equal %w[cs a b1 b end p], out.map { |s| s[:id] }
    assert out.last[:preview]
  end

  test "credits_last takes a break anchored before the preview with it" do
    slots = [
      { kind: "break", id: "pre", song_key: "meantime" },
      { kind: "item", id: "p", seq: 0, song_key: "meantime" },
      { kind: "item", id: "a", seq: 1, song_key: "a" }
    ]
    assert_equal %w[a pre p], Triptych::StageSync.credits_last(slots).map { |s| s[:id] }
  end

  test "credits_last leaves a single-song lane alone" do
    slots = [{ kind: "item", id: "p", seq: 0, song_key: "x" }]
    assert_equal slots, Triptych::StageSync.credits_last(slots)
  end
end
