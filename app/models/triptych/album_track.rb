module Triptych
  class AlbumTrack < ApplicationRecord
    belongs_to :album, inverse_of: :tracks
    belongs_to :work
    belongs_to :base_take, class_name: "Triptych::Take", optional: true

    validates :position, presence: true,
                         numericality: { only_integer: true, greater_than: 0 },
                         uniqueness: { scope: :album_id }
  end
end
