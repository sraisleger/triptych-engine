module Triptych
  class Spread < ApplicationRecord
    self.table_name = 'triptych_spreads'

    belongs_to :listener, polymorphic: true
    has_many :cards, class_name: 'Triptych::SpreadCard', foreign_key: :spread_id, dependent: :destroy

    validates :anchor_card_name, presence: true
    validates :alignment, presence: true
    validates :template_name, presence: true
    validates :drawn_at, presence: true
    validates :expires_at, presence: true

    scope :active, -> { where('expires_at > ?', Time.current) }
    scope :latest, -> { order(drawn_at: :desc) }
    # Practice readings (tarot player) never stand in for the daily spread.
    scope :daily, -> { where("COALESCE(json_extract(spread_data, '$.mode'), 'daily') != 'practice'") }
    scope :practice, -> { where("json_extract(spread_data, '$.mode') = 'practice'") }

    def self.for_listener(listener)
      where(listener: listener).daily.active.latest.first
    end

    def mode
      spread_data["mode"].presence || "daily"
    end

    def practice?
      mode == "practice"
    end

    def expired?
      expires_at <= Time.current
    end

    def phases
      spread_data['phases'] || []
    end

    def phase_cards
      cards.order(:position).to_a
    end

    def card_for_phase(phase)
      cards.find_by(phase: phase.to_s)
    end

    def phase_sequence
      phases.map(&:to_sym)
    end
  end
end
