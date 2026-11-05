module Triptych
  class StyleCohort < ApplicationRecord
    has_many :takes, dependent: :nullify

    validates :slug, presence: true, uniqueness: true
    validates :name, presence: true
  end
end
