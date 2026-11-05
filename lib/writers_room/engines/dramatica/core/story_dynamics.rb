module WritersRoom
	module Engines
		module Dramatica
			module Core
				class StoryDynamics
					attr_accessor :resolve, :growth, :approach, :mental_sex,
					              :driver, :limit, :outcome, :judgment,
					              :overall_story_domain, :main_character_domain,
					              :impact_character_domain, :relationship_domain

					RESOLVE_OPTIONS = [:change, :steadfast].freeze
					GROWTH_OPTIONS = [:stop, :start].freeze
					APPROACH_OPTIONS = [:doing, :being].freeze
					MENTAL_SEX_OPTIONS = [:male, :female].freeze
					DRIVER_OPTIONS = [:action, :decision].freeze
					LIMIT_OPTIONS = [:timelock, :optionlock].freeze
					OUTCOME_OPTIONS = [:success, :failure].freeze
					JUDGMENT_OPTIONS = [:good, :bad].freeze

					def initialize(**attrs)
						@resolve = attrs[:resolve]
						@growth = attrs[:growth]
						@approach = attrs[:approach]
						@mental_sex = attrs[:mental_sex]
						@driver = attrs[:driver]
						@limit = attrs[:limit]
						@outcome = attrs[:outcome]
						@judgment = attrs[:judgment]
						@overall_story_domain = attrs[:overall_story_domain]
						@main_character_domain = attrs[:main_character_domain]
						@impact_character_domain = attrs[:impact_character_domain]
						@relationship_domain = attrs[:relationship_domain]

						validate!
					end

					def complete?
						[
							resolve, growth, approach, mental_sex,
							driver, limit, outcome, judgment,
							overall_story_domain, main_character_domain,
							impact_character_domain, relationship_domain
						].all?
					end

					def character_dynamics
						{
							resolve: resolve,
							growth: growth,
							approach: approach,
							mental_sex: mental_sex
						}
					end

					def plot_dynamics
						{
							driver: driver,
							limit: limit,
							outcome: outcome,
							judgment: judgment
						}
					end

					def throughline_domains
						{
							overall_story: overall_story_domain,
							main_character: main_character_domain,
							impact_character: impact_character_domain,
							relationship: relationship_domain
						}
					end

					def story_type
						case [outcome, judgment]
						when [:success, :good]
							:triumph
						when [:success, :bad]
							:personal_tragedy
						when [:failure, :good]
							:personal_triumph
						when [:failure, :bad]
							:tragedy
						end
					end

					def to_h
						{
							character_dynamics: character_dynamics,
							plot_dynamics: plot_dynamics,
							throughline_domains: throughline_domains,
							story_type: story_type,
							complete: complete?
						}
					end

					def inspect
						"<StoryDynamics: #{story_type} | #{resolve}/#{growth}/#{approach} | OS:#{overall_story_domain} MC:#{main_character_domain}>"
					end

					private

					def validate!
						validate_option(:resolve, RESOLVE_OPTIONS) if resolve
						validate_option(:growth, GROWTH_OPTIONS) if growth
						validate_option(:approach, APPROACH_OPTIONS) if approach
						validate_option(:mental_sex, MENTAL_SEX_OPTIONS) if mental_sex
						validate_option(:driver, DRIVER_OPTIONS) if driver
						validate_option(:limit, LIMIT_OPTIONS) if limit
						validate_option(:outcome, OUTCOME_OPTIONS) if outcome
						validate_option(:judgment, JUDGMENT_OPTIONS) if judgment
						validate_domains if any_domain_set?
					end

					def validate_option(attr, valid_options)
						value = send(attr)
						return if valid_options.include?(value)
						raise ArgumentError, "Invalid #{attr}: #{value}. Must be one of #{valid_options.join(', ')}"
					end

					def validate_domains
						domains = [
							overall_story_domain,
							main_character_domain,
							impact_character_domain,
							relationship_domain
						].compact

						return if domains.empty?

						valid_domains = DomainStructure.domain_names
						invalid = domains.reject { |d| valid_domains.include?(d) }
						raise ArgumentError, "Invalid domains: #{invalid.join(', ')}" if invalid.any?

						if domains.size == 4 && domains.uniq.size != 4
							raise ArgumentError, "Each throughline must have a unique domain"
						end
					end

					def any_domain_set?
						[
							overall_story_domain,
							main_character_domain,
							impact_character_domain,
							relationship_domain
						].any?
					end
				end
			end
		end
	end
end
