module Triptych
  class CutEvent < ApplicationRecord
    belongs_to :cut, foreign_key: :cut_id, inverse_of: :cut_events
    belongs_to :seam, class_name: "Triptych::Seam", foreign_key: :seam_id, optional: true
    belongs_to :take, class_name: "Triptych::Take", foreign_key: :take_id, optional: true

    KINDS = %w[segment seam arrangement mode feedback].freeze

    validates :position, presence: true, uniqueness: { scope: :cut_id }
    validates :kind, presence: true, inclusion: { in: KINDS }

    scope :ordered, -> { order(:position) }
  end
end
