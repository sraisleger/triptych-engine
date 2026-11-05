require_relative "../triptych_test_helper"

class TestSongReadingsParser < Minitest::Test
  MARKDOWN = File.read(File.expand_path("../../data/song_readings.md", __dir__))

  def setup
    @parser = Triptych::SongReadings::Parser.new
    @readings = @parser.parse(MARKDOWN)
  end

  def test_parses_fifteen_readings_in_order
    assert_equal 15, @readings.size
    assert_equal (1..15).to_a, @readings.map { |r| r[:position] }
  end

  def test_first_reading_fields
    r = @readings.first
    assert_equal "Whiskey Sour", r[:title]
    assert_equal 44, r[:hexagram_number]
    assert_equal "Coming to Meet", r[:hexagram_name]
    assert_equal 5, r[:cards].size
    assert r[:cards].none? { |c| c["reversed"] }
    assert_equal "two_of_cups", r[:cards].first["slug"]
    assert_equal "CUPS", r[:cards].first["dir"]
    assert_includes r[:prose], "Hexagram 44 says the woman is too strong to marry"
  end

  def test_reversal_flags_parse
    r = @readings[1]
    assert_equal "Diminishing Returns", r[:title]
    reversed = r[:cards].select { |c| c["reversed"] }
    assert_equal %w[eight_of_pentacles queen_of_cups temperance], reversed.map { |c| c["slug"] }
    assert_equal "PENTACLES", reversed.first["dir"]
  end

  def test_every_card_resolves_to_a_suit_directory
    @readings.each do |r|
      r[:cards].each do |card|
        refute_nil card["dir"], "#{r[:title]}: unresolved card #{card['name'].inspect}"
        assert card["slug"].match?(/\A[a-z0-9_]+\z/)
      end
    end
  end

  def test_footer_note_not_absorbed_into_last_prose
    last = @readings.last
    assert_equal "Blind Love Atheist", last[:title]
    refute_includes last[:prose], "curated picks"
    assert_includes last[:prose], "the me I used to be"
  end

  def test_unknown_card_raises
    assert_raises KeyError do
      @parser.parse("**1. X** | Hexagram 1, Test\n*The Nonexistent Card*\nprose here\n")
    end
  end
end
