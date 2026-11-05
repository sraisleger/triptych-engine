module Subtext
	module Representations
		# Dynamic representation factory — generates representation classes at runtime
		# by analyzing type names and inferring methods/contracts.
		class DynamicFactory
			class << self
				attr_accessor :generation_strategies

				def generate_for_type(type, context = {})
					return @generated_types[type] if @generated_types&.key?(type)

					@generated_types ||= {}

					signature = analyze_type_signature(type, context)
					repr_class = synthesize_representation_class(signature)

					@generated_types[type] = repr_class
					repr_class
				end

				def clear_generated_types
					@generated_types = {}
				end

				def register_strategy(name, &block)
					@generation_strategies ||= {}
					@generation_strategies[name] = block
				end

				private

				def analyze_type_signature(type, context)
					{
						type_name: type,
						base_name: extract_base_name(type),
						modifiers: extract_modifiers(type),
						context: context,
						required_methods: infer_required_methods(type, context),
						contracts: infer_contracts(type, context)
					}
				end

				def extract_base_name(type)
					type.to_s.split("_").first.to_sym
				end

				def extract_modifiers(type)
					parts = type.to_s.split("_")
					parts[1..].map(&:to_sym)
				end

				def infer_required_methods(type, _context)
					methods = {}

					case extract_base_name(type)
					when :narrative
						methods[:speak] = { args: [:content], returns: :hash }
						methods[:act]   = { args: [:action], returns: :hash }
						methods[:think] = { args: [:thought], returns: :hash }
					when :research
						methods[:analyze]    = { args: [:data], returns: :hash }
						methods[:synthesize] = { args: [:components], returns: :hash }
					when :system
						methods[:resource_requirements] = { args: [], returns: :hash }
						methods[:system_interfaces]     = { args: [], returns: :array }
					else
						methods[:to_h] = { args: [], returns: :hash }
						methods[:to_s] = { args: [], returns: :string }
					end

					methods
				end

				def infer_contracts(type, _context)
					contracts = []
					base = extract_base_name(type)
					contracts << Contracts::Communicable if base == :narrative
					contracts << Contracts::Analyzable   if base == :research
					contracts << Contracts::Queryable    if base == :system
					contracts
				end

				def synthesize_representation_class(signature)
					Class.new(Base) do
						signature[:contracts].each { |contract| include contract }

						signature[:required_methods].each do |method_name, method_spec|
							define_method(method_name) do |*args|
								implement_method_from_spec(method_name, method_spec, args)
							end
						end

						signature[:modifiers].each do |modifier|
							define_method(:"#{modifier}?") { true }
						end

						define_method(:representation_signature) { signature }

						define_method(:inspect) do
							"<Subtext::Representations::Dynamic:#{signature[:type_name]} source=#{@source.class.name}>"
						end

						private

						define_method(:implement_method_from_spec) do |method_name, spec, args|
							case spec[:returns]
							when :hash
								{ method: method_name, source: @source.class.name, args: args, context: @context, 
modifiers: active_modifiers.map(&:type) }
							when :array
								[method_name, *args]
							when :string
								"#{method_name}(#{args.join(', ')})"
							end
						end
					end
				end
			end
		end
	end
end
