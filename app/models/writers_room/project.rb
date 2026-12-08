module WritersRoom
	class Project < ApplicationRecord
		# belongs_to :account removed (LFB-351) — host has no Account model;
		# account_id column is an inert soft reference.
		belongs_to :storyform, optional: true
		has_many :characters, dependent: :destroy
		has_many :scenes, dependent: :destroy
		has_many :story_specs, dependent: :destroy
		has_many :subtext_states, dependent: :destroy

		validates :name, presence: true

		# Status values: active, paused, completed, archived
		validates :status, inclusion: { in: %w[active paused completed archived] }

		scope :recent, -> { order(updated_at: :desc) }
		scope :active, -> { where(status: 'active') }

		def title
			name
		end

		def active?
			status == 'active'
		end

		def paused?
			status == 'paused'
		end

		def completed?
			status == 'completed'
		end

		def total_cost
			scenes.where.not(cost: nil).sum(:cost)
		end

		def total_llm_calls
			scenes.where.not(llm_calls: nil).sum(:llm_calls)
		end

		def completed_scenes_count
			scenes.where(status: 'completed').count
		end

		# === SUBTEXT INTEGRATION ===

		def subtext_workspace_name
			"project-#{id}"
		end

		def subtext_enabled?
			settings&.dig('subtext_enabled') || false
		end

		def enable_subtext!
			self.settings ||= {}
			self.settings['subtext_enabled'] = true
			save!
		end
	end
end
