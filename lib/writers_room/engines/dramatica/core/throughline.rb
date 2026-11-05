module WritersRoom
	module Engines
		module Dramatica
			module Core
				class Throughline
					attr_accessor :type, :domain, :signposts, :journeys, :progressions, :concern

					THROUGHLINE_TYPES = [:overall, :main, :impact, :relationship].freeze

					def initialize(type:, domain:, signposts: [], journeys: [], progressions: {}, concern: nil)
						@type = type
						@domain = domain
						@signposts = signposts
						@journeys = journeys
						@progressions = progressions
						@concern = concern

						validate_type!
					end

					def add_signpost(signpost, act_number)
						@signposts[act_number - 1] = signpost
					end

					def signpost_for_act(act_number)
						@signposts[act_number - 1]
					end

					def acts
						(1..4).to_a
					end

					def complete?
						signposts.size == 4 && signposts.all?
					end

					def perspective
						case type
						when :overall
							'they'
						when :main
							'I'
						when :impact
							'you'
						when :relationship
							'we'
						end
					end

					def narrative_focus
						case type
						when :overall
							'Objective plot - what happens externally'
						when :main
							'Subjective experience - personal struggle'
						when :impact
							'Alternative perspective - challenges worldview'
						when :relationship
							'Emotional connection - passionate heart'
						end
					end

					def to_h
						{
							type: type,
							domain: domain,
							perspective: perspective,
							narrative_focus: narrative_focus,
							concern: concern,
							signposts: signposts,
							journeys: journeys,
							progressions: progressions,
							complete: complete?
						}
					end

					def inspect
						"<Throughline: #{type} [#{domain}] #{signposts.size}/4 signposts>"
					end

					private

					def validate_type!
						return if THROUGHLINE_TYPES.include?(type)
						raise ArgumentError, "Invalid throughline type: #{type}. Must be one of #{THROUGHLINE_TYPES.join(', ')}"
					end
				end
			end
		end
	end
end
