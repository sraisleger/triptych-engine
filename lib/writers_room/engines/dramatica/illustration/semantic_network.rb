module WritersRoom
	module Engines
		module Dramatica
			module Illustration
				class SemanticNetwork
					attr_accessor :element, :nodes

					def initialize(element:, nodes: [])
						@element = element
						@nodes = nodes
					end

					def add_node(node)
						@nodes << node
					end

					def filter(context)
						filtered = nodes.select do |node|
							matches_context?(node, context)
						end

						filtered.sort_by { |node| node.calculate_fit(context) }.reverse
					end

					def find_by_concept(concept)
						nodes.find { |n| n.concept == concept }
					end

					def concepts
						nodes.map(&:concept)
					end

					def to_h
						{
							element: element,
							nodes: nodes.map(&:to_h),
							node_count: nodes.size
						}
					end

					private

					def matches_context?(node, context)
						return true if context.empty?

						genre_match = !context[:genre] || node.tags.include?(context[:genre])
						tone_match = !context[:tone] || node.tags.include?(context[:tone])
						setting_match = !context[:setting] || node.tags.include?(context[:setting])

						genre_match && tone_match && setting_match
					end
				end

				class SemanticNode
					attr_accessor :concept, :description, :examples, :tags, :relationships

					def initialize(concept:, description:, examples: [], tags: [], relationships: [])
						@concept = concept
						@description = description
						@examples = examples
						@tags = tags
						@relationships = relationships
					end

					def calculate_fit(context)
						score = 0.0

						score += 2.0 if context[:genre] && tags.include?(context[:genre])
						score += 1.5 if context[:tone] && tags.include?(context[:tone])
						score += 1.0 if context[:setting] && tags.include?(context[:setting])

						score += 0.5 * (tags & context.values).size

						score
					end

					def related_to?(target_concept, relationship_type = nil)
						relationships.any? do |rel|
							rel[:target] == target_concept &&
								(relationship_type.nil? || rel[:type] == relationship_type)
						end
					end

					def to_h
						{
							concept: concept,
							description: description,
							examples: examples,
							tags: tags,
							relationships: relationships
						}
					end

					def inspect
						"<SemanticNode: #{concept} [#{tags.join(', ')}]>"
					end
				end
			end
		end
	end
end
