module Triptych
  class SongReading < ApplicationRecord
    belongs_to :work, class_name: "Triptych::Work", optional: true

    validates :position, presence: true, uniqueness: true
    validates :title, :hexagram_name, :prose, presence: true
    validates :hexagram_number, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: 64 }

    scope :ordered, -> { order(:position) }

    def card_images
      Array(cards).map do |card|
        suffix = card["reversed"] ? "-rev" : ""
        { name: card["name"], reversed: card["reversed"], dir: card["dir"],
          file: "#{card['slug']}#{suffix}.webp" }
      end
    end
  end
end
