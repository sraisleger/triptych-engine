module Subtext
	module Interactions
		class InteractionGenome
			attr_reader :traits, :fitness_history

			def initialize(traits = {})
				@traits = {
					constraint_level:     rand(0.0..1.0),
					agency_multiplier:    rand(0.5..2.0),
					emergence_threshold:  rand(0.0..1.0),
					temporal_persistence: rand(0.1..1.0),
					role_fluidity:        rand(0.0..1.0)
				}.merge(traits)
				@fitness_history = []
			end

			def record_fitness(score)
				@fitness_history << score
			end

			def aggregate_fitness
				return 0.0 if @fitness_history.empty?
				@fitness_history.sum / @fitness_history.size.to_f
			end

			def fitness_trend
				return [] if @fitness_history.size < 2
				@fitness_history.each_cons(2).map { |prev, curr| curr - prev }
			end

			def improving?
				trend = fitness_trend
				trend.any? && trend.last > 0
			end

			def compare_fitness(other_genome)
				aggregate_fitness <=> other_genome.aggregate_fitness
			end

			def best_fitness
				@fitness_history.max || 0.0
			end

			def breed_with(other_genome, child_interaction_id)
				child_traits = {}
				@traits.each_key do |trait|
					child_traits[trait] = if rand < 0.8
						(@traits[trait] + other_genome.traits[trait]) / 2.0
					else
						rand(-1.0..3.0)
					                      end
				end

				Subtext::Events::EventStore.append(
					"subtext.system",
					event_type: "genome_bred",
					payload: {
						child_id:     child_interaction_id,
						child_traits: child_traits
					}
				)

				self.class.new(child_traits)
			end
		end
	end
end
