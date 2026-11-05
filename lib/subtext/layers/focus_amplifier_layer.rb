module Subtext
  module Layers
	class FocusAmplifierLayer < BaseLayer
	  DEFAULT_AMPLIFICATION  = 1.4
	  QUIET_NOISE_THRESHOLD  = 0.2

	  def initialize(amplification: DEFAULT_AMPLIFICATION, **opts)
		super(**opts)
		@amplification = amplification
	  end

	  protected

	  def transform(state)
		return state if state[:noise_level].to_f > QUIET_NOISE_THRESHOLD

		state.merge(
		  focus_modifier:          (state[:focus_modifier] || 1.0) * @amplification,
		  concentration:           (state[:concentration] || 1.0) * @amplification,
		  distraction_resistance:  (state[:distraction_resistance] || 1.0) * @amplification,
		  focus_amplified:         true
		)
	  end
	end
  end
end
