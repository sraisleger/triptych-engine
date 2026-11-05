module Subtext
  module Dimensions
	# RolesDimension leverages interaction awareness.
	class RolesDimension < Subtext::BaseDimension
	  # Stores pure data definitions of role modifiers keyed by interaction type
	  INTERACTION_MODIFIERS = {
		narrative: {
		  role_fluidity:         1.5,
		  character_consistency: 2.0,
		  improvisation_bonus:   1.3
		},
		research: {
		  analytical_focus:    2.0,
		  creative_penalty:    0.7,
		  collaboration_bonus: 1.2
		},
		ad_hoc: {
		  initiative_multiplier: 1.8,
		  constraint_resistance: 0.5,
		  exploration_bonus:     1.4
		}
	  }.freeze

	  def initialize(profile, config = {})
		super
		@active_interactions = []
	  end

	  def handle_interaction_phase(phase, interaction_type = nil)
		previous = current_state
		key = interaction_type.respond_to?(:name) ? interaction_type.name.underscore.to_sym : interaction_type.to_s.to_sym

		if phase == :closing || phase == :finalization
		  @active_interactions.delete(key)
		else
		  @active_interactions << key unless @active_interactions.include?(key)
		end

		emit_state_change!(previous: previous, current: current_state)
	  end

	  def current_state
		mods = {}
		@active_interactions.each do |key|
		  if INTERACTION_MODIFIERS.key?(key)
			INTERACTION_MODIFIERS[key].each do |k, v|
			  mods[k] ||= []
			  mods[k] << v
			end
		  end
		end

		# Average the modifiers if multiple interactions touch the same stat
		averaged_mods = mods.transform_values { |values| values.sum.to_f / values.size }

		{ role_modifiers: averaged_mods }
	  end
	end
  end
end
