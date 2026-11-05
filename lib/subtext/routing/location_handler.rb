module Subtext
	module Routing
		# Rez URI handler for the "subtext:" scheme.
		# Resolves "subtext:workspace/lab/zones/quiet" to a BehaviorStack
		# by converting the URI path back to dot-notation and looking up StackRegistry.
		class LocationHandler < Rez::UriHandler
			register "subtext"

			protected

			def perform_resolution(path, context = {})
				dot_path = path.gsub("/", ".")
				stack    = StackRegistry.resolve_closest(dot_path)

				if stack
					Rez::Result.Success(stack)
				else
					Rez::Result.Failure(
						"No BehaviorStack registered for path: #{dot_path}",
						:not_found
					)
				end
			end
		end
	end
end
