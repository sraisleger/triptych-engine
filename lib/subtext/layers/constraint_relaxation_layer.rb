module Subtext
	module Layers
		class ConstraintRelaxationLayer < BaseLayer
			def initialize(agent: nil, **opts)
				super(**opts)
				@agent = agent
			end

			protected

			def transform(state)
				penalty = cuffs_penalty(state)
				return state if penalty.nil?

				relaxed = [(state[:constraint_level] || 1.0) * (1.0 - penalty * 0.5), 0.05].max

				state.merge(
					constraint_level:       relaxed,
					cuffs_penalty_applied:  penalty,
					effective_freedom:      (1.0 - relaxed).clamp(0, 1)
				)
			end

			private

			def cuffs_penalty(state = {})
				agent = state[:agent] || @agent
				return nil unless agent&.respond_to?(:profile)
				cuffs = agent.profile.dimension(:cuffs)
				return nil unless cuffs
				cuffs.current_state[:penalty_multiplier]
			end
		end
	end
end
