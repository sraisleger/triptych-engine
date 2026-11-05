module WritersRoom
	module Engines
		module Dramatica
			module Core
				class ElementRegistry
					attr_reader :elements_by_id, :elements_by_path

					def initialize
						@elements_by_id = {}
						@elements_by_path = {}
						build_registry
					end

					def find_element(id_or_path)
						elements_by_id[id_or_path] || elements_by_path[id_or_path]
					end

					def all_elements
						elements_by_id.values
					end

					def elements_for_domain(domain)
						all_elements.select { |e| e.domain == domain }
					end

					def elements_for_type(domain, type)
						all_elements.select { |e| e.domain == domain && e.type == type }
					end

					def elements_for_variation(domain, type, variation)
						all_elements.select do |e|
							e.domain == domain && e.type == type && e.variation == variation
						end
					end

					def random_element
						all_elements.sample
					end

					def random_element_for(domain, type)
						elements_for_type(domain, type).sample
					end

					def register_element(element)
						@elements_by_id[element.id] = element
						@elements_by_path[element.full_path] = element
					end

					private

					def build_registry
						build_physics_elements
						build_placeholder_elements_for_other_domains
					end

					def build_physics_elements
						physics_data = DomainStructure::ELEMENTS[:physics]

						physics_data.each do |type_key, type_data|
							type_data.each do |variation_key, variation_data|
								variation_data.each do |element_key, element_config|
									element = Element.new(
										id: "physics_#{type_key}_#{variation_key}_#{element_key}",
										name: element_key.to_s.capitalize,
										domain: :physics,
										type: type_key,
										variation: variation_key,
										spatial_role: element_config[:spatial_role],
										temporal_order: element_config[:temporal_order]
									)
									register_element(element)
								end
							end
						end
					end

					def build_placeholder_elements_for_other_domains
						[:universe, :mind, :psychology].each do |domain|
							types = DomainStructure.types_for_domain(domain)
							types.each do |type|
								4.times do |i|
									element = Element.new(
										id: "#{domain}_#{type}_element_#{i + 1}",
										name: "#{type.to_s.capitalize} Element #{i + 1}",
										domain: domain,
										type: type,
										variation: type,
										spatial_role: Element::SPATIAL_ROLES[i],
										temporal_order: i + 1
									)
									register_element(element)
								end
							end
						end
					end
				end
			end
		end
	end
end
