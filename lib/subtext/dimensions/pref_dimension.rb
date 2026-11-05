module Subtext
  module Dimensions
	class PrefDimension < Subtext::BaseDimension
	  def initialize(profile, config = {})
		super
		@settings              = config[:defaults] || {}
		@preferences           = {}
		@performance_modifiers = {}
	  end

	  def set_preference(key, value, context = :global)
		previous = current_state
		@preferences[context] ||= {}
		@preferences[context][key] = value
		recalculate_performance_impact
		emit_state_change!(previous: previous, current: current_state)
	  end

	  def get_contextual_setting(key, context)
		@preferences.dig(context, key) ||
		@preferences.dig(:global, key) ||
		@settings[key]
	  end

	  def current_state
		{
		  preferences:           @preferences.dup,
		  performance_modifiers: @performance_modifiers.dup
		}
	  end

	  private

	  def recalculate_performance_impact
		# Compute modifiers based on specific pref combinations
		@performance_modifiers.clear

		global_prefs = @preferences[:global] || {}
		if global_prefs[:focus_mode] == true
		  @performance_modifiers[:concentration] = 1.2
		  @performance_modifiers[:awareness]     = 0.8
		end
	  end
	end
  end
end
