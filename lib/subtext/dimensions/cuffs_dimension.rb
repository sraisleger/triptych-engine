module Subtext
	module Dimensions

		# CuffsDimension integrates with the Cuffs library (rule system).
		# Maintains constraint adherence state and calculates penalties for violations.
	
		class CuffsDimension < Subtext::BaseDimension
			def initialize(profile, config = {})
				super
				# Assuming Cuffs::RuleSet or similar, but keeping it duck-typed
				@rule_set = config[:rule_set] || []
				@violations = []
				@current_penalty_multiplier = 1.0
			end

			def subscribe_to_tick
				Subtext::TickBus.subscribe do |msg|
					evaluate_rules(msg.data[:clock_source])
				end
			end

			def current_state
				{
					penalty_multiplier: @current_penalty_multiplier,
					active_violations:  @violations.dup
				}
			end

			def evaluate_rules(clock_source = nil)
				# Simplified constraint checking implementation
				previous = current_state

				# In a real Cuffs integration, we'd pass effective_state to Cuffs::Validator
				state_to_check = profile.object.respond_to?(:effective_state) ? profile.object.effective_state : profile.state

				@violations = @rule_set.select { |rule| rule.respond_to?(:violated_by?) && rule.violated_by?(state_to_check) }
				
				# 10% penalty per violation, max 90% penalty (0.1 multiplier)
				penalty = @violations.size * 0.10
				@current_penalty_multiplier = [1.0 - penalty, 0.1].max

				if previous != current_state
					emit_state_change!(previous: previous, current: current_state, clock_source: clock_source)
				end
			end
		end
	end
end
