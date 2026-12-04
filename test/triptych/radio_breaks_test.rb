# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../../lib", __dir__)

require "minitest/autorun"
require "active_support/all"
require "triptych"

Triptych::SchemaBridge.boot_in_memory_sqlite!

class RadioSongKeyTest < Minitest::Test
  def setup
    Obj.delete_all
    @lane = Triptych::Playlists::Lane.create!(name: "L")
  end

  def key_for(title)
    item = @lane.add_item!(file_path: "public/x/#{title}.mp3", snapshot: { "title" => title })
    Triptych::Radio::SongKey.for(item)
  end

  def test_strips_variant_suffix
    assert_equal "suckerpunch", key_for("Suckerpunch-2")
    assert_equal "vultures", key_for("vultures-4")
  end

  def test_clean_titles_parameterize
    assert_equal "suckerpunch", key_for("Suckerpunch")
    assert_equal "a-long-and-dead-end-road", key_for("A Long and Dead End Road")
    assert_equal "are-we-larping", key_for("Are We LARPing?")
    assert_equal "the-vacuum-of-your-love", key_for("The Vacuum of Your Love")
  end

  def test_apostrophes_fold_before_parameterizing
    assert_equal "mood-im-in", key_for("Mood I'm In")
    assert_equal "next-moves-on-you", key_for("Next Move's on You")
  end

  def test_preview_tracks
    assert_equal "preview", key_for("preview-1")
  end
end

class RadioBreakTest < Minitest::Test
  def setup
    Obj.delete_all
    @lane = Triptych::Playlists::Lane.create!(name: "L")
  end

  def test_defaults_to_draft
    brk = Triptych::Radio::Break.create!(name: "x", frmt: "callsign")
    assert_equal "draft", brk.status
    refute brk.approved?
  end

  def test_kind_validation
    assert_raises(ActiveRecord::RecordInvalid) do
      Triptych::Radio::Break.create!(name: "x", frmt: "weather")
    end
  end

  def test_placement_validation
    brk = Triptych::Radio::Break.new(name: "x", frmt: "dj_intro")
    brk.placement = "sideways"
    refute brk.valid?
  end

  def test_stream_url_strips_public_prefix
    brk = Triptych::Radio::Break.create!(name: "x", frmt: "callsign", status: "approved")
    brk.asset_path = "public/audio/breaks/call sign.mp3"
    assert_equal "/audio/breaks/call%20sign.mp3", brk.stream_url
  end

  def test_unvoiced_break_has_no_stream
    brk = Triptych::Radio::Break.create!(name: "x", frmt: "callsign")
    assert_nil brk.stream_url
    refute brk.voiced?
  end
end

class RadioScheduleTest < Minitest::Test
  def setup
    Obj.delete_all
    @lane = Triptych::Playlists::Lane.create!(name: "Night Band")
    @items = 6.times.map do |i|
      @lane.add_item!(
        file_path: "public/audio/catalog/x/song#{i}-1.mp3",
        audio_profile_id: i + 1,
        snapshot: { "title" => "Song#{i}-1", "duration_sec" => 200.0 }
      )
    end
  end

  def make_break(kind:, song: nil, placement: "floating", lane: :shared, status: "approved", name: nil)
    Triptych::Radio::Break.create!(
      name: name || "#{kind}-#{song || 'float'}-#{SecureRandom.hex(3)}",
      frmt: kind,
      status: status,
      parent_id: lane == :shared ? nil : lane.id,
      data: { "song_key" => song, "placement" => placement,
              "asset_path" => "public/audio/breaks/x.mp3", "duration_sec" => 8.0 }
    )
  end

  def slot_kinds(slots)
    slots.map { |s| s[:kind] }
  end

  def test_bare_lane_is_items_only
    slots = Triptych::Radio::Schedule.for(@lane)
    assert_equal 6, slots.size
    assert_equal ["item"] * 6, slot_kinds(slots)
    assert_equal "song0", slots.first[:song_key]
  end

  def test_callsign_cadence_and_tune_in
    make_break(kind: "callsign")
    slots = Triptych::Radio::Schedule.for(@lane)
    kinds = slot_kinds(slots)
    # tune-in + before idx 3 (after 3 items) = 2 callsigns
    assert_equal 2, kinds.count("break")
    assert_equal "break", kinds.first
    assert_equal 8, slots.size
  end

  def test_draft_breaks_never_air
    make_break(kind: "callsign", status: "draft")
    slots = Triptych::Radio::Schedule.for(@lane)
    assert_equal 6, slots.size
  end

  def test_before_break_precedes_its_song
    make_break(kind: "dj_intro", song: "song2", placement: "before")
    slots = Triptych::Radio::Schedule.for(@lane)
    titles = slots.map { |s| s[:kind] == "item" ? s[:song_key] : "BREAK" }
    pos = titles.index("BREAK")
    assert_equal "song2", titles[pos + 1]
  end

  def test_after_break_follows_its_song
    make_break(kind: "dj_outro", song: "song1", placement: "after")
    slots = Triptych::Radio::Schedule.for(@lane)
    keys = slots.map { |s| s[:kind] == "item" ? s[:song_key] : "BREAK" }
    pos = keys.index("BREAK")
    assert_equal "song1", keys[pos - 1]
  end

  def test_before_break_wins_gap_over_prev_after_break
    make_break(kind: "dj_outro", song: "song1", placement: "after", name: "OUTRO")
    make_break(kind: "dj_intro", song: "song2", placement: "before", name: "INTRO")
    slots = Triptych::Radio::Schedule.for(@lane)
    breaks = slots.select { |s| s[:kind] == "break" }
    assert_equal 1, breaks.size, "at most one break per gap"
    assert_equal "INTRO", breaks.first[:title]
  end

  def test_channel_scoped_beats_shared
    make_break(kind: "dj_intro", song: "song2", placement: "before", name: "SHARED")
    make_break(kind: "dj_intro", song: "song2", placement: "before", lane: @lane, name: "SCOPED")
    slots = Triptych::Radio::Schedule.for(@lane)
    breaks = slots.select { |s| s[:kind] == "break" }
    assert_equal "SCOPED", breaks.first[:title]
  end

  def test_talk_short_cap_one_per_listen
    make_break(kind: "talk_short", song: "song1", placement: "after", name: "TS1")
    make_break(kind: "talk_short", song: "song4", placement: "before", name: "TS2")
    slots = Triptych::Radio::Schedule.for(@lane)
    ts = slots.select { |s| s[:kind] == "break" && s[:break_kind] == "talk_short" }
    assert_equal 1, ts.size
  end

  def test_floating_rotates_through_pool
    make_break(kind: "callsign", name: "CALL-A")
    make_break(kind: "commercial", name: "AD-B")
    long_lane = Triptych::Playlists::Lane.create!(name: "Long")
    8.times do |i|
      long_lane.add_item!(file_path: "public/x/s#{i}.mp3", snapshot: { "title" => "s#{i}" })
    end
    slots = Triptych::Radio::Schedule.for(long_lane)
    breaks = slots.select { |s| s[:kind] == "break" }
    names = breaks.map { |b| b[:title] }
    assert_includes names, "CALL-A"
    assert_includes names, "AD-B"
    # tune-in + before idx3 + before idx6 = 3 floats
    assert_equal 3, breaks.size
  end

  def test_cadence_tunable_in_lane_settings
    @lane.write_setting("breaks", { "tune_in_callsign" => false, "callsign_every" => 2 })
    @lane.save!
    make_break(kind: "callsign")
    slots = Triptych::Radio::Schedule.for(@lane)
    kinds = slot_kinds(slots)
    # no tune-in; before idx 2, 4 = 2 callsigns
    refute_equal "break", kinds.first
    assert_equal 2, kinds.count("break")
  end
end
