module Triptych
  class Session < ApplicationRecord
    belongs_to :listener, polymorphic: true, optional: true
    belongs_to :spread, foreign_key: :spread_id, optional: true
    belongs_to :current_take, class_name: "Triptych::Take", foreign_key: :current_take_id, optional: true
    belongs_to :wall, class_name: "Musicwall::Wall", foreign_key: :wall_id, optional: true
    belongs_to :album, class_name: "Triptych::Album", foreign_key: :album_id, optional: true
    belongs_to :album_variant, class_name: "Triptych::AlbumVariant", foreign_key: :album_variant_id, optional: true

    has_many :cuts, dependent: :destroy
    has_many :feedback_events, dependent: :destroy

    STREAM_MODES = %w[masters split_track multitrack].freeze
    STATES = %w[live paused closed].freeze

    validates :stream_mode, inclusion: { in: STREAM_MODES }

    scope :live,    -> { where(state: "live") }
    scope :closed,  -> { where(state: "closed") }

    def live?
      state == "live"
    end

    def closed?
      state == "closed"
    end
  end
end
