# frozen_string_literal: true

require "test_helper"

class StageArtTest < ActiveSupport::TestCase
  test "deals minor, court and major; the major is the song's own card" do
    art = Triptych::StageArt.for_song("The Gondolier", suit: "swords")
    minor, court, major = art[:cards]
    assert_equal %w[minor court major], art[:cards].map { |c| c[:kind] }
    assert major[:matched]
    assert_match(%r{tarot/major/gondolier-1\.}, major[:img])
    assert_match(%r{tarot/swords/}, minor[:img])
    assert_match(/swords-(page|knight|queen|king)/, court[:img])
  end

  test "unmatched songs get a stable stand-in major" do
    a = Triptych::StageArt.for_song("No Such Song", suit: "cups")
    b = Triptych::StageArt.for_song("No Such Song", suit: "cups")
    assert_not a[:cards].last[:matched]
    assert_equal a[:cards].map { |c| c[:img] }, b[:cards].map { |c| c[:img] }
  end

  test "suits follow the lane" do
    assert_equal "swords", Triptych::StageArt.suit_for("mt")
    assert_equal "cups", Triptych::StageArt.suit_for("bla")
    assert_equal "pentacles", Triptych::StageArt.suit_for("ea")
    assert_equal "wands", Triptych::StageArt.suit_for("custom")
  end

  test "major follows the album number" do
    assert_match(%r{gondolier-2\.}, Triptych::StageArt.major_file("the-gondolier", 2))
    assert_match(%r{meantime-3\.}, Triptych::StageArt.major_file("meantime", 3))
    # no album (wands lanes) falls back to a numbered variant
    assert_match(%r{absolution-[123]\.}, Triptych::StageArt.major_file("absolution", nil))
  end

  test "every song-named major file resolves" do
    stems = Dir.glob(File.join(Triptych::StageArt::ROOT, "tarot/major/*-[123].{png,jpg,jpeg,webp}"))
               .map { |p| File.basename(p).sub(/-[123]\..*\z/, "") }.uniq
    stems.each do |stem|
      assert Triptych::StageArt.major_file(stem.tr("_", "-")), "no match for #{stem}"
    end
    assert stems.size > 10
  end

  test "variant suffixes resolve to the album plate" do
    assert Triptych::StageArt.for_song("Meantime-1")[:plate].to_s.include?("meantime")
  end

  test "plates follow the album and breaks have their own" do
    assert_match(%r{artwork/landscape/the-gondolier-1\.}, Triptych::StageArt.for_song("The Gondolier", suit: "swords")[:plate])
    assert_match(%r{artwork/landscape/the-gondolier-2\.}, Triptych::StageArt.for_song("The Gondolier", suit: "cups")[:plate])
    assert_match(%r{artwork/landscape/the-gondolier-3\.}, Triptych::StageArt.for_song("The Gondolier", suit: "pentacles")[:plate])
    assert_match(%r{artwork/landscape/breaks-2\.}, Triptych::StageArt.break_plate("cups"))
    assert Triptych::StageArt.for_song("The Gondolier")[:plate]
  end
end
