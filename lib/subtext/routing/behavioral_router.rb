module Subtext
	module Routing
		# BehavioralRouter sits on top of the tri-layer stack (Rez + Reg).
		# It handles two resolution patterns:
		#   1. Exact / prefix match: delegates directly to StackRegistry via Rez
		#   2. Wildcard / parameterized patterns: internal pattern matcher
		#
		# Usage:
		#   router = BehavioralRouter.new
		#   router.register("workspace.lab.zones.quiet", quiet_stack)
		#   result = router.route("workspace.lab.zones.quiet", agent: agent)
		#   stack  = result.value!
		#   
		class BehavioralRouter
			attr_reader :patterns

			def initialize
				@patterns = []
			end

			# Register an exact dot-path to a BehaviorStack.
			def register(dot_path, stack)
				StackRegistry.register(dot_path, stack)
			end

			# Register a parameterized pattern (e.g. "workspace/:region/zones/:zone").
			# The block receives extracted params and should return a BehaviorStack.
			def pattern(pattern_str, &block)
				@patterns << { pattern: pattern_str, handler: block }
			end

			# Resolve a dot-path (or URI string) to a BehaviorStack.
			# Returns a Rez::Result (Success with BehaviorStack | Failure with reason).
			def route(path, context = {})
				# Normalize: accept both dot-path and subtext: URIs
				uri = path.start_with?("subtext:") ? path : "subtext:#{path.gsub('.', '/')}"

				# 1. Try Rez / StackRegistry resolution
				result = Rez.resolve(uri, context)
				return result if result.success?

				# 2. Fall back to parameterized patterns
				dot_path = path.start_with?("subtext:") ? path.sub(/^subtext:/, "").gsub("/", ".") : path
				@patterns.each do |entry|
					params = match_pattern(entry[:pattern], dot_path)
					if params
						stack = entry[:handler].call(params.merge(context))
						return Rez::Result.Success(stack)
					end
				end

				Rez::Result.Failure("No route matched: #{path}", :no_route)
			end

			private

			def match_pattern(pattern, path)
				pattern_parts = pattern.split(".")
				path_parts = path.split(".")
				return nil unless pattern_parts.length == path_parts.length

				params = {}
				pattern_parts.each_with_index do |part, i|
					if part.start_with?(":")
						params[part[1..].to_sym] = path_parts[i]
					elsif part != path_parts[i]
						return nil
					end
				end
				params
			end
		end
	end
end
