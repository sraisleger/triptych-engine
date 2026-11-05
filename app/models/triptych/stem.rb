module Triptych
  class Stem < ApplicationRecord
    belongs_to :take, foreign_key: :take_id, inverse_of: :stems

    validates :role, presence: true
    validates :file_path, presence: true

    VOCAL_ROLES = %w[lead_vocals backing_vocals].freeze

    scope :vocals,     -> { where(role: VOCAL_ROLES) }
    scope :instrument, -> { where.not(role: VOCAL_ROLES) }
    scope :sparse,     -> { where(sparse: true) }

    def vocal?
      VOCAL_ROLES.include?(role)
    end
  end
end
