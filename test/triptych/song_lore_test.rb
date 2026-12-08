# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../../lib", __dir__)

require "minitest/autorun"
require "active_support/all"
require "tmpdir"
require "triptych"

Triptych::SchemaBridge.boot_in_memory_sqlite!

class RadioSongLoreTest < Minitest::Test
  def setup
    Obj.delete_all
    @dir = Pathname.new(Dir.mktmpdir("song-lore-test"))
    File.write(@dir.join("quiet-song.md"), <<~MD)
      ---
      type: song
      title: Quiet Song
      date: 2026-12-05
      quiet-between-us:
        host_name: Dr. Julian Mercer
        guests_and_status: Elena, one estranged collaborator
        physical_anchor: the blue enamel kettle
        unspoken_truth: neither of them asked the other to stay
        thematic_bridge: what is left unsaid becomes the song
      ---

      [Verse 1]
      The kettle remembers the rain.
    MD
  end

  def teardown
    FileUtils.remove_entry(@dir) if @dir&.exist?
  end

  def test_parses_quiet_between_us_frontmatter
    lore = Triptych::Radio::SongLore.for("quiet-song", root: @dir)

    assert_equal "Dr. Julian Mercer", lore["host_name"]
    assert_equal "the blue enamel kettle", lore["physical_anchor"]
    assert_equal "what is left unsaid becomes the song", lore["thematic_bridge"]
    assert Triptych::Radio::SongLore.present?(lore)
  end

  def test_prompt_lines_use_generator_prompt_labels
    lines = Triptych::Radio::SongLore.prompt_lines(Triptych::Radio::SongLore.for("quiet-song", root: @dir))

    assert_includes lines.join("\n"), "Physical anchor: the blue enamel kettle"
    assert_includes lines.join("\n"), "Turning point / unspoken truth: neither of them asked the other to stay"
  end

  def test_premise_prefers_handwritten_quiet_lore
    lane = Triptych::Playlists::Lane.create!(name: "Meantime")
    item = nil
    4.times do |idx|
      title = idx == 2 ? "Quiet Song" : "Other #{idx}"
      item = lane.add_item!(file_path: "public/x/#{title.parameterize}.mp3", snapshot: { "title" => title }) if idx == 2
      lane.add_item!(file_path: "public/x/other-#{idx}.mp3", snapshot: { "title" => title }) unless idx == 2
    end

    lore = Triptych::Radio::SongLore.for("quiet-song", root: @dir)
    premise = nil
    Triptych::Radio::SongLore.stub(:for, lore) do
      premise = Triptych::Radio::Writers::Premise.for(lane: lane, item: item)
    end

    assert_equal "quiet_between_us_lore", premise[:source]
    assert_match(/zero-parody The Quiet Between Us/, premise[:text])
    assert_match(/blue enamel kettle/, premise[:text])
    assert_equal lore, premise[:lore]
  end
end
