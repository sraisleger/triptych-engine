# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../../lib", __dir__)

require "minitest/autorun"
require "active_support/all"
require "triptych"

Triptych::SchemaBridge.boot_in_memory_sqlite!

class FeedbackRatingTest < Minitest::Test
  def setup
    Obj.delete_all
    @lane = Triptych::Playlists::Lane.create!(name: "Test Lane")
    @item = @lane.add_item!(
      file_path: "public/audio/catalog/5-Suckerpunch/Suckerpunch-2.mp3",
      audio_profile_id: 42,
      snapshot: { "title" => "Suckerpunch-2", "duration_sec" => 270.0 }
    )
  end

  def test_explicit_rating_record
    row = Triptych::Feedback::Rating.record!(
      item: @item, rating: "fav", affect: %w[moved nostalgic],
      lane_id: @lane.id, at_seconds: 63.5, heard_seconds: 210.0, completed: false
    )
    assert row.persisted?
    assert_equal @item.id, row.parent_id
    assert_equal "fav", row.rating
    assert_equal %w[moved nostalgic], row.affect
    assert_equal 63.5, row.at_seconds
    assert_equal 210.0, row.heard_seconds
    assert_equal 42, row.audio_profile_id
    assert_equal @lane.id.to_s, row.lane_id
    assert row.explicit?
    refute row.completed?
  end

  def test_invalid_rating_rejected
    assert_raises(ActiveRecord::RecordInvalid) do
      Triptych::Feedback::Rating.record!(item: @item, rating: "meh")
    end
  end

  def test_invalid_affect_rejected
    assert_raises(ActiveRecord::RecordInvalid) do
      Triptych::Feedback::Rating.record!(item: @item, rating: "up", affect: ["euphoric"])
    end
  end


  def test_implicit_completion_act
    row = Triptych::Feedback::Rating.record!(
      item: @item, lane_id: @lane.id, heard_seconds: 268.0,
      heard_pct: 0.99, completed: true, source: "implicit"
    )
    assert_nil row.rating
    refute row.explicit?
    assert row.completed?
    assert_in_delta 0.99, row.heard_pct
    assert_equal "implicit", row.source
  end

  def test_current_map_supersedes_by_latest
    Triptych::Feedback::Rating.record!(item: @item, rating: "down", lane_id: @lane.id)
    sleep 0.01
    Triptych::Feedback::Rating.record!(item: @item, rating: "fav", affect: %w[intense], lane_id: @lane.id)

    map = Triptych::Feedback::Rating.current_map
    assert_equal "fav", map[@item.id]["rating"]
    assert_equal %w[intense], map[@item.id]["affect"]
  end

  def test_current_map_ignores_implicit_rows
    Triptych::Feedback::Rating.record!(item: @item, completed: true, heard_pct: 1.0, source: "implicit")
    assert_empty Triptych::Feedback::Rating.current_map
  end

  def test_favs_scope
    Triptych::Feedback::Rating.record!(item: @item, rating: "fav")
    Triptych::Feedback::Rating.record!(item: @item, rating: "down")
    assert_equal 1, Triptych::Feedback::Rating.favs.count
  end

  def test_affect_vocabulary_is_eight_entries
    assert_equal 8, Triptych::Feedback::Rating::AFFECTS.size
    assert_equal "😢", Triptych::Feedback::Rating::AFFECTS["moved"][:emoji]
  end
end
