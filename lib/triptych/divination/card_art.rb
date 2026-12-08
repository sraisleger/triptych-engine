# frozen_string_literal: true

module Triptych
  module Divination
    # Resolves illustrated card artwork shipped in app/assets/images.
    #
    # Standard deck: <SUIT>/<card_slug>.webp with a "-rev" reversed variant
    # (MAJOR/the_fool.webp, CUPS/ace_of_cups-rev.webp). Album decks live in
    # cards/<code>/ and are handled by AlbumDeck. Paths are returned relative
    # to the images root (asset logical paths) and only when the file exists,
    # so views never ask the asset pipeline for a missing image.
    module CardArt
      IMAGES_ROOT = File.expand_path("../../../app/assets/images", __dir__)
      CARD_BACK = "cards/SYZYGY/cardbacking_f29e40ba.webp"

      module_function

      def slug_for(name)
        name.to_s.downcase.gsub(/['’]/, "").gsub(/[^a-z0-9]+/, "_").gsub(/\A_|_\z/, "")
      end

      def standard_path(card, reversed: nil)
        name = card.is_a?(Hash) ? (card[:name] || card["name"]) : card
        suit = card.is_a?(Hash) ? (card[:suit] || card["suit"]) : nil
        suit ||= WritersRoom::Engines::Divination::TarotData.find_by_name(name.to_s)&.dig(:suit)
        flipped = reversed.nil? && card.is_a?(Hash) ? (card[:reversed] || card["reversed"]) == true : reversed == true
        folder = suit.to_s.upcase
        slug = slug_for(name)
        candidates = []
        candidates << "#{folder}/#{slug}-rev.webp" if flipped
        candidates << "#{folder}/#{slug}.webp"
        candidates.find { |path| exist?(path) }
      end

      def card_back
        exist?(CARD_BACK) ? CARD_BACK : nil
      end

      def exist?(logical_path)
        logical_path.present? && File.file?(File.join(IMAGES_ROOT, logical_path))
      end
    end
  end
end
