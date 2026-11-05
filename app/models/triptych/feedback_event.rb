module Triptych
  class FeedbackEvent < ApplicationRecord
    belongs_to :session, foreign_key: :session_id, inverse_of: :feedback_events
    belongs_to :seam, class_name: "Triptych::Seam", foreign_key: :seam_id, optional: true
    belongs_to :take, class_name: "Triptych::Take", foreign_key: :take_id, optional: true

    KINDS = %w[like boost bail hold skip mood_mismatch energy_high energy_low instrument_highlight].freeze

    validates :kind, presence: true, inclusion: { in: KINDS }
  end
end
