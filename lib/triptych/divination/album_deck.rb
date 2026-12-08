# frozen_string_literal: true

module Triptych
  module Divination
    # Album decks — the non-standard illustrated cards in
    # app/assets/images/cards/<code>/ (one deck per album). A card may share a
    # name with a standard arcana (The Devil), name a song (Vultures), or be an
    # original figure (The Saloon). Every card resolves to:
    #
    #   arcana   — the standard card the SpreadEngine deals from (direct name
    #              match, else the curated RESONANCE table below)
    #   song_key — the song it depicts, when a data/lyrics/<key>.md exists;
    #              drawing a song card locks that song into the playlist
    #
    # The registry is built from the filesystem, so new art dropped into a
    # deck folder appears without code changes (unmapped originals fall back
    # to a stable keyword/hash resonance).
    module AlbumDeck
      DECKS = {
        "mt" => { code: "MT", album: "Meantime", station: "KMTM 96.9" },
        "ea" => { code: "E&A", album: "Entropy & Atrophy", station: "KROT 106.9" },
        "bla" => { code: "BLA", album: "Blind Love Atheist", station: "WVDO 99.9" }
      }.freeze

      # Operator-editable correspondences for cards that are not standard
      # arcana by name. Keys are card slugs (hash/variant suffixes removed).
      RESONANCE = {
        "absolution" => "Judgement",
        "contrition" => "The Hanged Man",
        "eurydice" => "The Lovers",
        "gondolier" => "Death",
        "vultures" => "The Tower",
        "rumination_blues" => "The Hermit",
        "the_saloon" => "Wheel of Fortune",
        "the_wasteland" => "The Star",
        "the_thief" => "The Moon",
        "purgatory" => "Judgement",
        "voodoo" => "The High Priestess",
        "the_countess" => "The Empress",
        "the_nonbelievers" => "The Hierophant",
        "samsara" => "Wheel of Fortune",
        "the_grifter" => "The Magician",
        "the_underground" => "The Moon",
        "watchers" => "Justice"
      }.freeze

      IMAGE_EXT = /\.(webp|png|jpe?g)\z/i
      HASH_SUFFIX = /_[0-9a-f]{8}\z/
      VARIANT_SUFFIX = /\d+\z/

      module_function

      def keys
        DECKS.keys
      end

      def deck?(key)
        DECKS.key?(key.to_s)
      end

      def meta(key)
        DECKS[key.to_s]
      end

      def cards(key)
        info = meta(key)
        return [] unless info

        dir = File.join(CardArt::IMAGES_ROOT, "cards", info[:code])
        return [] unless Dir.exist?(dir)

        Dir.children(dir).sort.filter_map do |file|
          next unless file.match?(IMAGE_EXT)

          slug = File.basename(file, ".*").sub(HASH_SUFFIX, "").sub(VARIANT_SUFFIX, "")
          next if slug.blank? || slug.start_with?("gemini_generated") || slug.downcase.start_with?("gemini")

          build_card(key.to_s, info, slug.downcase, "cards/#{info[:code]}/#{file}")
        end.uniq { |card| card[:slug] }
      end

      def find(key, slug)
        cards(key).find { |card| card[:slug] == slug.to_s }
      end

      def build_card(deck_key, info, slug, image)
        direct = WritersRoom::Engines::Divination::TarotData.find_by_name(display_name(slug))
        arcana = direct&.dig(:name) || RESONANCE[slug] || fallback_arcana(slug)
        {
          deck: deck_key,
          album: info[:album],
          slug: slug,
          name: display_name(slug),
          image: image,
          arcana: arcana,
          correspondence: direct ? "standard arcana" : (RESONANCE.key?(slug) ? "curated resonance" : "keyword resonance"),
          song_key: song_key_for(slug)
        }
      end

      def display_name(slug)
        slug.split("_").each_with_index.map do |word, idx|
          idx.positive? && %w[of the and].include?(word) ? word : word.capitalize
        end.join(" ")
      end

      def song_key_for(slug)
        base = slug.tr("_", "-")
        [base, "the-#{base}", base.sub(/\Athe-/, "")].uniq.find do |key|
          Triptych::Radio::SongKey.lyrics_path(key)
        end
      end

      def fallback_arcana(slug)
        majors = WritersRoom::Engines::Divination::TarotData.major_arcana
        words = slug.split("_") - %w[the of and]
        hit = majors.max_by do |card|
          Array(card[:keywords]).count { |kw| words.any? { |w| kw.to_s.include?(w) } }
        end
        best = Array(hit&.dig(:keywords)).any? { |kw| words.any? { |w| kw.to_s.include?(w) } } ? hit : nil
        (best || majors[slug.sum % majors.size])[:name]
      end
    end
  end
end
