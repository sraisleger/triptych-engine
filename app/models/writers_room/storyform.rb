module WritersRoom
	class Storyform < ApplicationRecord
		# belongs_to :account removed (LFB-351) — host has no Account model;
		# account_id column is an inert soft reference.
		has_many :projects, dependent: :nullify

		validates :name, presence: true

		# Status values: draft, complete, archived
		validates :status, inclusion: { in: %w[draft complete archived] }

		scope :recent, -> { order(created_at: :desc) }
		scope :by_status, ->(status) { where(status: status) }

		def complete?
			status == 'complete'
		end

		def draft?
			status == 'draft'
		end

		def summary
			structure.dig('summary') || generate_summary
		end

		private

		def generate_summary
			return "Empty storyform" if structure.blank?
			
			parts = []
			parts << "Resolve: #{dynamics['resolve']}" if dynamics['resolve']
			parts << "Outcome: #{dynamics['outcome']}" if dynamics['outcome']
			parts << "Judgment: #{dynamics['judgment']}" if dynamics['judgment']
			
			parts.join(", ")
		end
	end
end
