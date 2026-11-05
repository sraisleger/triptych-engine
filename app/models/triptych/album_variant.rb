module Triptych
  class AlbumVariant < ApplicationRecord
    KEYS = %w[A B C].freeze

    belongs_to :album, inverse_of: :variants
    belongs_to :style_cohort

    validates :key, presence: true, inclusion: { in: KEYS },
                   uniqueness: { scope: :album_id }
    validates :name, presence: true

    scope :ordered, -> { order(:key) }
  end
end
