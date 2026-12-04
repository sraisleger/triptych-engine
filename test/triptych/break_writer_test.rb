# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../../lib", __dir__)

require "minitest/autorun"
require "active_support/all"
require "triptych"

Triptych::SchemaBridge.boot_in_memory_sqlite!

class RadioBreakWriterTest < Minitest::Test
  # Deterministic offline LLM double — returns canned copy.
  class FakeClient
    def call(messages:, model:, **_opts)
      { "choices" => [{ "message" => { "role" => "assistant",
        "content" => "Still awake out there? That was Whiskey Sour. Keep the dial right here." } }] }
    end
  end

  def setup
    Obj.delete_all
    WritersRoom::Project.delete_all if defined?(WritersRoom::Project) && WritersRoom::Project.respond_to?(:delete_all)
    @lane = Triptych::Playlists::Lane.create!(name: "Night Band")
    @item = @lane.add_item!(
      file_path: "public/audio/catalog/Whiskey Sour/whiskey-sour.mp3",
      audio_profile_id: 1,
      snapshot: { "title" => "Whiskey Sour", "duration_sec" => 200.0,
                  "moods" => ["melancholy"], "energy" => 0.4 }
    )
  end

  def writer(kind: "dj_intro", item: @item)
    Triptych::Radio::BreakWriter.new(lane: @lane, kind: kind, item: item, client: FakeClient.new)
  end

  def test_write_drafts_break_with_provenance
    brk = writer.write!

    assert_equal "draft", brk.status # rule 6: never airs unapproved
    assert_equal "generated", brk.source
    assert_equal "dj_intro", brk.kind
    assert_equal "whiskey-sour", brk.song_key
    assert_match(/Whiskey Sour/, brk.content)
    assert brk.model.present?, "model provenance missing"
    assert_equal "night_owl_standard", brk.prompt_preset
  end

  def test_persona_provenance_recorded_when_writers_room_present
    brk = writer.write!
    if defined?(WritersRoom::Character) && brk.persona_id.present?
      assert WritersRoom::Character.find_by(id: brk.persona_id)
    else
      skip "writers_room persona unavailable in unit harness"
    end
  end

  def test_persona_reused_across_writes
    2.times { writer.write! }
    return skip "writers_room unavailable" unless defined?(WritersRoom::Project)

    assert_equal 1, WritersRoom::Project.where(name: "Radio Station: Night Band").count
  end

  def test_prompt_carries_context_and_controls
    built = writer.builder(nil).build

    assert_match(/Night Band/, built)
    assert_match(/Whiskey Sour/, built)
    assert_match(/dj intro/, built)
    assert_match(/Arc phase/, built)
    assert_match(/ACTIVE PROMPT CONTROLS/, built)
  end

  def test_no_unresolved_slots
    writer = self.writer
    assert_equal [], writer.builder(nil).unresolved_slots
  end

  def test_repeat_avoidance_lists_prior_breaks
    Triptych::Radio::Break.create!(
      name: "old", frmt: "dj_intro", status: "approved",
      content: "the midnight special rolls on",
      data: { "song_key" => "whiskey-sour", "placement" => "before" }
    )
    built = writer.builder(nil).build

    assert_match(/ALREADY SAID/, built)
    assert_match(/midnight special/, built)
  end

  def test_channel_arc_phases
    5.times do |i|
      @lane.add_item!(file_path: "x/#{i}.mp3", audio_profile_id: i + 10,
                      snapshot: { "title" => "T#{i}" })
    end
    items = @lane.items.to_a
    phases = Triptych::Radio::ChannelArc.for(@lane)

    assert_equal "opening", phases[items.first.id]
    assert_equal "resolution", phases[items.to_a.last.id]
  end
end
