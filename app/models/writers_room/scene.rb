module WritersRoom
	class Scene < ApplicationRecord
		include WritersRoom::BlishPublishable

		SCENE_PHASES = %w[opening rising_action midpoint climax falling_action resolution].freeze

		belongs_to :project
		has_many :reviews, class_name: 'SceneReview', dependent: :destroy

		validates :name, presence: true

		# Status values: draft, running, paused, stopped, completed, failed
		enum :status, { draft: 'draft', running: 'running', paused: 'paused', stopped: 'stopped', completed: 'completed', failed: 'failed' }

		scope :recent, -> { order(created_at: :desc) }
		scope :by_status, ->(status) { where(status: status) }

		def characters
			return [] if character_ids.blank?
			project.characters.where(id: character_ids)
		end

		def running?
			status == 'running'
		end

		def completed?
			status == 'completed'
		end

		def draft?
			status == 'draft'
		end

		def generated?
			generated
		end

		# === SUBTEXT SCENE PHASES ===

		def current_phase
			settings&.dig('current_phase') || 'opening'
		end

		def current_phase=(phase)
			self.settings ||= {}
			self.settings['current_phase'] = phase
		end

		def advance_phase!
			idx = SCENE_PHASES.index(current_phase) || 0
			next_phase = SCENE_PHASES[idx + 1] || 'resolution'
			self.current_phase = next_phase
			save!
			next_phase
		end

		def phase_progress
			idx = SCENE_PHASES.index(current_phase) || 0
			(idx + 1).to_f / SCENE_PHASES.size
		end

		def duration
			return nil unless started_at && completed_at
			completed_at - started_at
		end

		private
	end
end
