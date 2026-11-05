module Triptych
  class Album < ApplicationRecord
    STATES = %w[live archived].freeze
    VARIANT_KEYS = %w[A B C].freeze

    has_many :tracks, class_name: "Triptych::AlbumTrack", foreign_key: :album_id,
                      inverse_of: :album, dependent: :destroy
    has_many :variants, class_name: "Triptych::AlbumVariant", foreign_key: :album_id,
                        inverse_of: :album, dependent: :destroy
    has_many :works, through: :tracks

    validates :slug, presence: true, uniqueness: true
    validates :title, presence: true
    validates :state, inclusion: { in: STATES }

    before_validation :default_slug

    scope :live, -> { where(state: "live") }

    def tracks_ordered
      tracks.order(:position)
    end

    def variants_ordered
      variants.order(:key)
    end

    private

    def default_slug
      return if slug.present? || title.blank?
      self.slug = title.downcase.gsub(/[^a-z0-9]+/, "-").gsub(/^-|-$/, "")
    end
  end
end
