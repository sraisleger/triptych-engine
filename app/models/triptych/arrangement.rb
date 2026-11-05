module Triptych
  class Arrangement < ApplicationRecord
    belongs_to :take, foreign_key: :take_id, inverse_of: :arrangements, optional: true

    validates :slug, presence: true
    validates :name, presence: true

    ORIGINS = %w[preset derived listener].freeze
  end
end
