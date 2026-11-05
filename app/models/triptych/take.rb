module Triptych
  class Take < ApplicationRecord
    belongs_to :work,          foreign_key: :work_id, inverse_of: :takes
    belongs_to :style_cohort,  foreign_key: :style_cohort_id, optional: true

    has_many :stems,     dependent: :destroy
    has_many :sections,  dependent: :destroy
    has_many :arrangements, dependent: :destroy
    has_many :segments,  dependent: :destroy

    has_many :from_seams, class_name: "Triptych::Seam",
      through: :sections, source: :outgoing_seams
    has_many :to_seams, class_name: "Triptych::Seam",
      through: :sections, source: :incoming_seams

    validates :kind, presence: true, inclusion: %w[song cover remix mashup cut]

    scope :with_librosa_bpm, -> { where(bpm_source: "librosa") }
    scope :segmented,        -> { where(segment_status: "ready") }
    scope :pending_segment,  -> { where(segment_status: "pending") }

    def capabilities_for_mode
      caps = capabilities || {}
      {
        masters:     caps["masters"] || master_path.present?,
        split_track: caps["split_track"] || stems.any? { |s| s.bus == "vocal" },
        multitrack:  caps["multitrack"] || stems.where.not(role: nil).distinct.count(:role) >= 3
      }
    end
  end
end
