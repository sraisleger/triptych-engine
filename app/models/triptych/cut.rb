module Triptych
  class Cut < ApplicationRecord
    include Triptych::BlishPublishable

    belongs_to :session, foreign_key: :session_id, inverse_of: :cuts
    belongs_to :forked_from, class_name: "Triptych::Cut", foreign_key: :forked_from_id, optional: true

    has_many :cut_events, -> { order(:position) }, dependent: :destroy
    has_many :forks, class_name: "Triptych::Cut", foreign_key: :forked_from_id

    RENDER_STATES = %w[pending rendering ready failed].freeze

    validates :slug, presence: true, uniqueness: true

    scope :ready,     -> { where(render_state: "ready") }
    scope :promoted,  -> { where(promoted: true) }

    def ready?
      render_state == "ready"
    end

    def lineage_chain
      chain = []
      current = self
      while current
        chain.unshift(current)
        current = current.forked_from
      end
      chain
    end
  end
end
