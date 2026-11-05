module WritersRoom
	module Engines
		module Dramatica
			module Generators
				class StoryformGenerator
					attr_reader :element_registry, :quad_manager

					def initialize
						@element_registry = Core::ElementRegistry.new
						@quad_manager = Core::QuadManager.new
					end

					def generate_storyform(partial_dynamics = {}, preferred_critical_element = nil)
						dynamics = complete_dynamics(partial_dynamics)
						critical_element = select_critical_element(dynamics, preferred_critical_element)
						structure = initialize_structure
						encoded_structure = apply_encoding(structure, dynamics, critical_element)
						throughlines = construct_throughlines(encoded_structure, dynamics)
						characters = distribute_characters(encoded_structure, dynamics)

						Core::Storyform.new(
							id: generate_storyform_id,
							dynamics: dynamics,
							critical_element: critical_element,
							structure: encoded_structure,
							throughlines: throughlines,
							objective_characters: characters,
							metadata: {
								generated_at: Time.now,
								generator_version: '1.0.0'
							}
						)
					end

					def generate_random_storyform
						random_dynamics = {
							resolve: Core::StoryDynamics::RESOLVE_OPTIONS.sample,
							growth: Core::StoryDynamics::GROWTH_OPTIONS.sample,
							approach: Core::StoryDynamics::APPROACH_OPTIONS.sample,
							mental_sex: Core::StoryDynamics::MENTAL_SEX_OPTIONS.sample,
							driver: Core::StoryDynamics::DRIVER_OPTIONS.sample,
							limit: Core::StoryDynamics::LIMIT_OPTIONS.sample,
							outcome: Core::StoryDynamics::OUTCOME_OPTIONS.sample,
							judgment: Core::StoryDynamics::JUDGMENT_OPTIONS.sample
						}

						generate_storyform(random_dynamics)
					end

					private

					def complete_dynamics(partial_dynamics)
						completed = partial_dynamics.dup

						completed[:resolve] ||= Core::StoryDynamics::RESOLVE_OPTIONS.sample
						completed[:growth] ||= Core::StoryDynamics::GROWTH_OPTIONS.sample
						completed[:approach] ||= Core::StoryDynamics::APPROACH_OPTIONS.sample
						completed[:mental_sex] ||= Core::StoryDynamics::MENTAL_SEX_OPTIONS.sample
						completed[:driver] ||= Core::StoryDynamics::DRIVER_OPTIONS.sample
						completed[:limit] ||= Core::StoryDynamics::LIMIT_OPTIONS.sample
						completed[:outcome] ||= Core::StoryDynamics::OUTCOME_OPTIONS.sample
						completed[:judgment] ||= Core::StoryDynamics::JUDGMENT_OPTIONS.sample

						assign_throughline_domains(completed) unless all_domains_assigned?(completed)

						Core::StoryDynamics.new(**completed)
					end

					def assign_throughline_domains(dynamics)
						domains = Core::DomainStructure.domain_names.shuffle

						dynamics[:overall_story_domain] ||= domains[0]
						dynamics[:main_character_domain] ||= calculate_mc_domain(dynamics, domains)
						dynamics[:impact_character_domain] ||= calculate_ic_domain(dynamics, domains)
						dynamics[:relationship_domain] ||= calculate_relationship_domain(dynamics, domains)
					end

					def calculate_mc_domain(dynamics, available_domains)
						return dynamics[:main_character_domain] if dynamics[:main_character_domain]

						used = [dynamics[:overall_story_domain]].compact
						remaining = available_domains - used

						if dynamics[:approach] == :doing
							remaining.include?(:physics) ? :physics : remaining.first
						else
							remaining.include?(:psychology) ? :psychology : remaining.first
						end
					end

					def calculate_ic_domain(dynamics, available_domains)
						return dynamics[:impact_character_domain] if dynamics[:impact_character_domain]

						used = [
							dynamics[:overall_story_domain],
							dynamics[:main_character_domain]
						].compact
						(available_domains - used).first
					end

					def calculate_relationship_domain(dynamics, available_domains)
						return dynamics[:relationship_domain] if dynamics[:relationship_domain]

						used = [
							dynamics[:overall_story_domain],
							dynamics[:main_character_domain],
							dynamics[:impact_character_domain]
						].compact
						(available_domains - used).first
					end

					def all_domains_assigned?(dynamics)
						[
							dynamics[:overall_story_domain],
							dynamics[:main_character_domain],
							dynamics[:impact_character_domain],
							dynamics[:relationship_domain]
						].all?
					end

					def select_critical_element(dynamics, preferred = nil)
						if preferred
							element_registry.find_element(preferred)
						else
							select_critical_element_from_dynamics(dynamics)
						end
					end

					def select_critical_element_from_dynamics(dynamics)
						domain = dynamics.overall_story_domain
						types = Core::DomainStructure.types_for_domain(domain)
						type = types.sample

						element_registry.random_element_for(domain, type)
					end

					def initialize_structure
						{
							domains: build_all_domains,
							types: build_all_types,
							variations: build_all_variations,
							elements: build_all_elements
						}
					end

					def build_all_domains
						Core::DomainStructure.domain_names.map do |domain_name|
							{
								name: domain_name,
								info: Core::DomainStructure.domain_info(domain_name)
							}
						end
					end

					def build_all_types
						Core::DomainStructure.domain_names.flat_map do |domain|
							Core::DomainStructure.types_for_domain(domain).map do |type|
								{
									domain: domain,
									name: type,
									display_name: Core::DomainStructure.type_name(domain, type)
								}
							end
						end
					end

					def build_all_variations
						[]
					end

					def build_all_elements
						element_registry.all_elements
					end

					def apply_encoding(structure, dynamics, critical_element)
						structure
					end

					def construct_throughlines(structure, dynamics)
						{
							overall: build_throughline(:overall, dynamics.overall_story_domain, dynamics),
							main: build_throughline(:main, dynamics.main_character_domain, dynamics),
							impact: build_throughline(:impact, dynamics.impact_character_domain, dynamics),
							relationship: build_throughline(:relationship, dynamics.relationship_domain, dynamics)
						}
					end

					def build_throughline(type, domain, dynamics)
						types = Core::DomainStructure.types_for_domain(domain)
						signposts = types.map { |t| Core::DomainStructure.type_name(domain, t) }

						Core::Throughline.new(
							type: type,
							domain: domain,
							signposts: signposts,
							journeys: [],
							progressions: {},
							concern: signposts.first
						)
					end

					def distribute_characters(structure, dynamics)
						[
							Characters::ArchetypeTemplates.create_archetypal_character(
								:protagonist,
								name: 'Protagonist'
							),
							Characters::ArchetypeTemplates.create_archetypal_character(
								:antagonist,
								name: 'Antagonist'
							)
						]
					end

					def generate_storyform_id
						"storyform_#{Time.now.to_i}_#{rand(1000..9999)}"
					end
				end
			end
		end
	end
end
