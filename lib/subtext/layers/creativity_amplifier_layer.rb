module Subtext
	module Layers
		class CreativityAmplifierLayer < BaseLayer
			DEFAULT_AMPLIFICATION = 1.5

			SANDBOX_CONTEXTS = %i[dream_state simulation quantum].freeze

			def initialize(amplification: DEFAULT_AMPLIFICATION, **opts)
				super(**opts)
				@amplification = amplification
			end

			protected

			def transform(state)
				return state unless sandbox_context?(state)

				state.merge(
					creativity_modifier:  (state[:creativity_modifier] || 1.0) * @amplification,
					constraint_level:     [(state[:constraint_level] || 1.0) * 0.6, 0.1].max,
					exploration_modifier: (state[:exploration_modifier] || 1.0) * @amplification,
					creativity_amplified: true
				)
			end

			private

			def sandbox_context?(state)
				state[:sandbox_mode] == true ||
					SANDBOX_CONTEXTS.include?(state[:interaction_type])
			end
		end
	end
end
