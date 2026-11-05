module Triptych
  class SpreadCard < ApplicationRecord
    self.table_name = 'triptych_spread_cards'

    belongs_to :spread, class_name: 'Triptych::Spread', foreign_key: :spread_id

    validates :position, presence: true, uniqueness: { scope: :spread_id }
    validates :phase, presence: true
    validates :card_name, presence: true
    validates :card_type, presence: true

    def major?
      card_type == 'major'
    end

    def court?
      card_type == 'court'
    end

    def minor?
      card_type == 'minor'
    end

    def reversed?
      reversed == true
    end

    def axis
      axis_data || {}
    end

    def roman_numeral
      return nil unless major?
      ROMAN_NUMERALS[position] || position.to_s
    end

    ROMAN_NUMERALS = %w[0 I II III IV V VI VII VIII IX X XI XII XIII XIV XV XVI XVII XVIII XIX XX XXI].freeze
  end
end
