# frozen_string_literal: true

module Triptych
  # StageArt — resolves artwork for /trip/stage from app/assets/images:
  # album covers, per-song landscape plates (artwork/landscape) and the
  # tarot deck (tarot/major + one folder per suit).
  #
  # Each song is dealt a hand of three cards:
  #   major — the song's own major arcana (tarot/major/<song>-<album>.<ext>,
  #           album 1=MT 2=BLA 3=E&A); otherwise a stable stand-in from the
  #           un-numbered pool
  #   minor — a pip/ace of the lane's suit
  #   court — a page/knight/queen/king of the lane's suit
  # Minor and court are a stable hash pick per song for now (same song, same
  # hand) until explicit song->card ties move into a YAML config.
  module StageArt
    ROOT = File.expand_path("../../assets/images", __dir__)
    ART  = "artwork/album"
    PLATE_DIR = "artwork/landscape"
    EXT  = /\.(webp|png|jpe?g)\z/i
    COVERS = {
      "mt"  => "#{ART}/covers/meantime.png",
      "bla" => "#{ART}/covers/blind_love_atheist.png",
      "ea"  => "#{ART}/covers/entropy_and_atrophy.png"
    }.freeze
    CARDBACK = "tarot/cardbacking.webp"
    CARDBACK_THUMB = "tarot/thumbs/cardbacking.webp"

    # lane slot -> suit (operator mapping 2026-12-13)
    SUITS = { "mt" => "swords", "bla" => "cups", "ea" => "pentacles" }.freeze
    DEFAULT_SUIT = "wands"

    # major arcana convention: tarot/major/<song_slug>-<album>.<ext> where
    # album is 1 (MT), 2 (BLA), 3 (E&A); ext is webp/png/jpg/jpeg
    ALBUM_FOR_SUIT = { "swords" => 1, "cups" => 2, "pentacles" => 3 }.freeze
    MAJOR_FILE = /-[123]\.(webp|png|jpe?g)\z/i

    PIPS = %w[ace 02 03 04 05 06 07 08 09 10].freeze
    COURTS = %w[page knight queen king].freeze
    PIP_WORDS = { "ace" => "Ace", "02" => "Two", "03" => "Three", "04" => "Four", "05" => "Five", "06" => "Six",
                  "07" => "Seven", "08" => "Eight", "09" => "Nine", "10" => "Ten" }.freeze

    module_function

    def cover(key) = COVERS[key]

    def suit_for(slot_key) = SUITS.fetch(slot_key.to_s, DEFAULT_SUIT)

    # slug => { album_number => path } from artwork/landscape/<slug>-<album>.<ext>
    # (album 1=MT 2=BLA 3=E&A; breaks-<album> are the station-break plates)
    def plates
      @plates ||= Dir.glob(File.join(ROOT, PLATE_DIR, "*")).sort.each_with_object({}) do |path, map|
        next unless File.file?(path) && File.basename(path).match?(EXT)

        m = File.basename(path, ".*").match(/\A(.+?)[-\s](\d+)\z/) or next
        slug = norm(m[1].delete("'’").tr("_", " ").parameterize)
        (map[slug] ||= {})[m[2].to_i] ||= "#{PLATE_DIR}/#{File.basename(path)}"
      end
    end

    # the album's plate for a song slug; lanes without an album take any variant
    def plate_for(slug, album = nil)
      variants = plates[slug] || {}
      variants[album] || variants.min_by(&:first)&.last
    end

    def break_plate(suit = DEFAULT_SUIT) = plate_for("breaks", ALBUM_FOR_SUIT[suit])

    # Hand for one song: { plate:, cards: [{ kind:, img:, name:, matched: }] }
    def for_song(title, suit: DEFAULT_SUIT)
      key = Triptych::Radio::SongKey.from_title(title)
      slug = norm(key)
      { plate: plate_for(slug, ALBUM_FOR_SUIT[suit]), cards: [minor(slug, suit), court(slug, suit), major(key, suit)] }
    end

    def major(key, suit = DEFAULT_SUIT)
      img = major_file(key, ALBUM_FOR_SUIT[suit])
      matched = img.present?
      img ||= standins[pick(norm(key), "major", standins.size)]
      { kind: "major", img: img, thumb: thumb_for(img), matched: matched, name: card_name(img, "major") }
    end

    def minor(slug, suit)
      files = suit_files(suit).select { |f| PIPS.include?(suffix(f, suit)) }
      img = files[pick(slug, "minor", files.size)]
      { kind: "minor", img: img, thumb: thumb_for(img), matched: false, name: card_name(img, suit) }
    end

    def court(slug, suit)
      files = suit_files(suit).select { |f| COURTS.include?(suffix(f, suit).split("-").first) }
      img = files[pick(slug, "court", files.size)]
      { kind: "court", img: img, thumb: thumb_for(img), matched: false, name: card_name(img, suit) }
    end

    # song slug -<album>.<ext>; album preferred, falls back to any numbered
    # variant (or none when only stand-ins exist)
    def major_file(key, album = nil)
      bases = [key, norm(key)].uniq.filter_map { |b| b.to_s.tr("-", "_").presence }
      files = majors.select do |f|
        stem = File.basename(f, ".*")
        bases.any? { |b| stem.match?(/(?:\A|_)#{Regexp.escape(b)}-[123]\z/) }
      end
      return nil if files.empty?

      files.min_by { |f| n = File.basename(f)[/-([123])\./, 1]; n == album.to_s ? 0 : (n&.to_i || 9) }
    end

    def majors
      @majors ||= Dir.glob(File.join(ROOT, "tarot/major/*"))
                     .select { |p| File.file?(p) && File.basename(p).match?(EXT) }
                     .sort.map { |p| "tarot/major/#{File.basename(p)}" }
    end

    # any tarot/major art that isn't a <song>-<album> file (extras, discards in
    # the per-album subdirs, un-numbered one-offs) — the stand-in pool
    def standins
      @standins ||= Dir.glob(File.join(ROOT, "tarot/major/**/*"))
                       .select { |p| File.file?(p) && File.basename(p).match?(EXT) && !File.basename(p).match?(MAJOR_FILE) }
                       .sort.map { |p| p.delete_prefix("#{ROOT}/") }
    end

    def suit_files(suit)
      (@suit_files ||= {})[suit] ||= Dir.glob(File.join(ROOT, "tarot", suit, "*")).sort
                                        .select { |p| File.basename(p).match?(EXT) }.map { |p| "tarot/#{suit}/#{File.basename(p)}" }
    end

    # 512px webp derivative written by scripts/tarot_thumbnails.rb; nil when absent
    def thumb_for(img)
      return nil if img.blank?

      thumb = img.sub(%r{\Atarot/}, "tarot/thumbs/").sub(/\.[a-z]+\z/i, ".webp")
      File.file?(File.join(ROOT, thumb)) ? thumb : nil
    end

    def suffix(file, suit) = File.basename(file, ".*").delete_prefix("#{suit}-")

    def card_name(img, suit)
      base = File.basename(img.to_s, ".*")
      if suit == "major"
        return base.sub(/-[123]\z/, "").sub(/_[0-9a-f]{6,}\z/i, "").sub(/\Atarot-card\z/i, "").tr("-_", "  ").squish.titleize
      end

      parts = base.delete_prefix("#{suit}-").split("-")
      rank = PIP_WORDS[parts.first] || parts.first.to_s.capitalize
      title = PIP_WORDS.key?(parts.first) ? rank : rank
      epithet = parts.drop(1).join(" ").titleize
      "#{title} of #{suit.capitalize}#{epithet.empty? ? '' : " — #{epithet}"}"
    end

    def pick(slug, salt, size)
      return 0 if size.zero?

      Zlib.crc32("#{slug}:#{salt}") % size
    end

    def norm(slug) = slug.sub(/\A(the|a|are-we)-/, "")
  end
end
