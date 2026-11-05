module Subtext
	module Routing
		# Thread-safe Reg-backed store of named BehaviorStacks.
		# Keys are i18n dot-paths: "workspace.lab.zones.quiet"
		class StackRegistry < Reg::Registry
			class << self
				def instance
					@instance ||= new
				end

				def register(path, stack)     = instance.register(path.to_s, stack)
				def resolve(path)             = instance.resolve(path.to_s)
				def registered?(path)         = instance.registered?(path.to_s)
				def all_paths                 = instance.all_paths
				def resolve_closest(path)     = instance.resolve_closest(path)
				def unregister(path)          = instance.unregister(path.to_s)
			end

			def all_paths
				keys
			end

			# Find the best-matching registered stack for a given dot-path.
			# Falls back to progressively shorter prefix matches (parent namespace).
			def resolve_closest(path)
				parts = path.to_s.split(".")
				parts.length.downto(1) do |len|
					candidate = parts.first(len).join(".")
					return resolve(candidate) if registered?(candidate)
				end
				nil
			end

			def unregister(path)
				delete(path.to_s)
			end
		end
	end
end
