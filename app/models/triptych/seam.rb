module Triptych
  class Seam < ApplicationRecord
    belongs_to :from_section, class_name: "Triptych::Section", foreign_key: :from_section_id
    belongs_to :to_section,   class_name: "Triptych::Section", foreign_key: :to_section_id

    has_many :cut_events, foreign_key: :seam_id
    has_many :feedback_events, foreign_key: :seam_id

    RELATIONS = %w[shift change deepen self].freeze
    GRADES = %w[excellent good usable risky].freeze
    BRIDGE_STRATEGIES = %w[crossfade tempo_bridge hard_cut transition_asset].freeze

    validates :relation, presence: true, inclusion: { in: RELATIONS }
    validates :quantize, inclusion: { in: %w[section bar beat immediate] }

    scope :excellent, -> { where(grade: "excellent") }
    scope :good_or_better, -> { where(grade: %w[excellent good]) }
    scope :usable_or_better, -> { where(grade: %w[excellent good usable]) }
    scope :by_relation, ->(rel) { where(relation: rel) }
    scope :top_rated, -> { order(Arel.sql("COALESCE(rating, score) DESC")) }

    def measured_rating?
      plays && plays >= 5 && rating.present?
    end

    def effective_score
      measured_rating? ? rating : score
    end

    def bail_rate
      return 0 if plays.nil? || plays.zero?
      bailed.to_f / plays
    end
  end
end
