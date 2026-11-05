module Triptych
  class Section < ApplicationRecord
    belongs_to :take, foreign_key: :take_id, inverse_of: :sections

    has_many :outgoing_seams, class_name: "Triptych::Seam",
      foreign_key: :from_section_id, dependent: :destroy
    has_many :incoming_seams, class_name: "Triptych::Seam",
      foreign_key: :to_section_id, dependent: :destroy

    validates :position, presence: true, uniqueness: { scope: :take_id }
    validates :kind, presence: true
    validates :start_time, presence: true
    validates :end_time, presence: true

    scope :ordered, -> { order(:position) }
    scope :high_energy, -> { where("energy > ?", 0.6) }
    scope :vocals, -> { where(vocal_present: true) }

    def duration
      end_time - start_time
    end

    def midpoint
      (start_time + end_time) / 2.0
    end
  end
end
