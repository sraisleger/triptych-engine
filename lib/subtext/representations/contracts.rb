module Subtext
	module Representations
		module Contracts
			module Communicable
				def speak(content, style: :default); end
				def listen(message); end
				def understand?(concept); end
			end

			module Analyzable
				def analyze(subject); end
				def synthesize(components); end
				def evaluate(criteria); end
			end

			module Collaborative
				def contribute_to(project); end
				def coordinate_with(others); end
				def share_knowledge(topic); end
			end

			module Queryable
				def responds_to?(query_type); end
				def execute_query(query); end
				def explain_capabilities; end
			end
		end
	end
end
