module Subtext
	module Representations
		class Engine
			attr_reader :source

			def initialize(source_object)
				@source = source_object
				@representations = source_object.class.representation_registry
				@context_cache = {}
				@active_modulations = {}
			end

			def as(representation_type, context = {})
				cache_key = "#{representation_type}_#{context.hash}"
				return @context_cache[cache_key] if @context_cache[cache_key]

				base_repr = get_representation(representation_type, context)
				modulated_repr = apply_context_modulations(base_repr, context)

				@context_cache[cache_key] = modulated_repr
			end

			def as_observed_by(observer, context = {})
				relationship_context = extract_relationship_context(observer, context)
				ForObserver.new(@source, observer, relationship_context)
			end

			def has_representation?(type)
				@representations.key?(type) || can_generate_dynamically?(type)
			end

			def invalidate_cache
				@context_cache.clear
			end

			def available_representations
				@representations.keys + dynamic_representation_types
			end

			private

			def get_representation(type, context = {})
				repr_class = @representations[type]

				repr_class ||= generate_dynamic_representation(type, context)

				raise "Representation not found: #{type}" unless repr_class
				repr_class.new(@source, context)
			end

			def apply_context_modulations(base_repr, context)
				return base_repr if context.empty?

				context[:modifier]&.call(base_repr)

				if context[:stack]
					merged_context = context[:stack].merged
					base_repr.apply_context_layers(merged_context)
				end

				base_repr
			end

			def extract_relationship_context(observer, context)
				{
					type: context[:relationship] || :peer,
					permissions: context[:permissions] || [],
					visibility: context[:visibility] || :default
				}
			end

			def can_generate_dynamically?(type)
				type.is_a?(Symbol) && !type.to_s.start_with?("_")
			end

			def generate_dynamic_representation(type, context)
				return nil unless defined?(Subtext::Representations::DynamicFactory)
				DynamicFactory.generate_for_type(type, context)
			end

			def dynamic_representation_types
				[]
			end
		end
	end
end
