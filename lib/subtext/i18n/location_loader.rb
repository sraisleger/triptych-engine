module Subtext
	module I18n
		# Hydrates BehaviorStacks from i18n YAML and registers them in StackRegistry.
		#
		# Expected YAML shape (config/locales/subtext_locations.en.yml):
		#   en:
		#     subtext_locations:
		#       workspace:
		#         laboratory:
		#           middleware: [Subtext::Layers::EnvironmentalPressureLayer, Subtext::Layers::CollectiveInfluenceLayer]
		#           zones:
		#             quiet:
		#               middleware: [Subtext::Layers::FocusAmplifierLayer]
		#               environmental_factors:
		#                 noise_level: 0.1
		#                 
		class LocationLoader
			DEFAULT_TRANSLATION_KEYS = %w[subtext_locations behavioral_locations].freeze
			DEFAULT_LOCALE_GLOBS = ["config/locales/**/*.yml", "config/locales/**/*.yaml"].freeze
			SKIPPED_KEYS = %w[middleware environmental environmental_factors effects subscribers].freeze

			class << self
				def load!(
					router: Subtext::Routing::StackRegistry,
					locale: ::I18n.locale,
					reload: false,
					translation_keys: DEFAULT_TRANSLATION_KEYS,
					load_path_globs: DEFAULT_LOCALE_GLOBS,
					base_path: Dir.pwd,
					strict: false
				)
					new_paths = append_load_paths!(base_path: base_path, globs: load_path_globs)
					::I18n.reload! if reload || new_paths.any?

					locations = merged_locations(locale: locale, translation_keys: translation_keys)
					traverse(router, locations, [], strict: strict)
				end

				def reload!(
					router: Subtext::Routing::StackRegistry,
					locale: ::I18n.locale,
					translation_keys: DEFAULT_TRANSLATION_KEYS,
					load_path_globs: DEFAULT_LOCALE_GLOBS,
					base_path: Dir.pwd,
					strict: false
				)
					load!(
						router: router,
						locale: locale,
						reload: true,
						translation_keys: translation_keys,
						load_path_globs: load_path_globs,
						base_path: base_path,
						strict: strict
					)
				end

				private

				def append_load_paths!(base_path:, globs:)
					existing = ::I18n.load_path.map(&:to_s)
					new_paths = Array(globs).flat_map do |glob|
						Dir.glob(File.expand_path(glob, base_path))
					end.uniq.sort.reject { |path| existing.include?(path) }

					::I18n.load_path.concat(new_paths)
					new_paths
				end

				def merged_locations(locale:, translation_keys:)
					Array(translation_keys).each_with_object({}) do |key, combined|
						payload = ::I18n.t(key.to_s, locale: locale, default: {})
						next unless payload.is_a?(Hash)

						deep_merge_hash!(combined, symbolize_hash(payload))
					end
				end

				def traverse(router, hash, path, strict:)
					return unless hash.is_a?(Hash)

					hash.each do |key, value|
						next if skip_key?(key)

						current = path + [key.to_s]

						register_stack(router, current.join("."), value, strict: strict) if stack_config?(value)

						traverse(router, value, current, strict: strict) if value.is_a?(Hash)
					end
				end

				def skip_key?(key)
					SKIPPED_KEYS.include?(key.to_s)
				end

				def stack_config?(value)
					value.is_a?(Hash) && (value.key?(:middleware) || value.key?("middleware"))
				end

				def register_stack(router, dot_path, config, strict: false)
					stack = Subtext::Layers::BehaviorStack.new(dot_path)
					middleware = config[:middleware] || config["middleware"]
					env_factors = config[:environmental_factors] || config["environmental_factors"] ||
						config[:environmental] || config["environmental"] || {}

					normalize_middleware_entries(middleware).each do |entry|
						klass_name, options = entry.is_a?(Hash) ? entry.first : [entry, {}]
						klass = resolve_layer_class(klass_name, strict: strict)
						next unless klass

						merged_opts = (options || {}).merge(env_factors.transform_keys(&:to_sym))
						stack.add_layer(klass, **merged_opts)
					end

					router.register(dot_path, stack)
				end

				def resolve_layer_class(klass_name, strict: false)
					name = klass_name.to_s
					candidates = [name]
					candidates << "Subtext::Layers::#{name}" unless name.include?("::")

					candidates.each do |candidate|
						return Object.const_get(candidate)
					rescue NameError
						next
					end

					raise NameError, "Unresolvable middleware class: #{klass_name}" if strict

					warn "[Subtext::I18n::LocationLoader] Skipping unresolvable middleware class: #{klass_name}"
					nil
				end

				def normalize_middleware_entries(middleware)
					return [] if middleware.nil?
					return middleware.map { |k, v| { k => v || {} } } if middleware.is_a?(Hash)

					Array(middleware)
				end

				def symbolize_hash(value)
					return value unless value.is_a?(Hash)

					value.each_with_object({}) do |(key, child), memo|
						memo[key.to_sym] = child.is_a?(Hash) ? symbolize_hash(child) : child
					end
				end

				def deep_merge_hash!(base, extra)
					extra.each do |key, value|
						if base[key].is_a?(Hash) && value.is_a?(Hash)
							deep_merge_hash!(base[key], value)
						else
							base[key] = value
						end
					end

					base
				end
			end
		end
	end
end
