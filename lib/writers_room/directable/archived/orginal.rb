

###############################################
# frozen_string_literal: true

require "yaml"
require "json"

# A hypermedia-inspired prompt control system where controls define themselves
# and the LLM interpolates the behavior space
module PromptControls
	VERSION = "0.1.0"
	
	class Error < StandardError; end
	
	# A control definition that the LLM interprets
	class Control
		attr_reader :name, :description, :type, :scale, :range_anchors,
		            :scenario, :examples, :metadata, :tags

		def initialize(definition)
			@name = definition[:control]
			@description = definition[:description]
			@type = definition[:type]
			@scale = parse_scale(definition[:scale])
			@range_anchors = definition[:range] || {}
			@scenario = definition[:scenario]
			@examples = definition[:examples] || {}
			@metadata = definition[:metadata] || {}
			@tags = definition[:tags] || []
		end

		def to_prompt_fragment(value)
			# Generate the prompt fragment that describes this control at this value
			<<~FRAGMENT.strip
				---
				CONTROL ACTIVATION: #{@name}
				Description: #{@description}
				Type: #{@type}
				Scale: #{@scale}
				Current Value: #{value}

				Range Anchors (interpolate between these):
				#{format_range_anchors}

				#{scenario_context}
				#{examples_context}

				INSTRUCTION: Modulate your response according to this control at value #{value}.
				Interpolate between the defined anchor points to achieve the appropriate effect.
				---
			FRAGMENT
		end

		def serialize
			{
				control: @name,
				description: @description,
				type: @type,
				scale: @scale,
				range: @range_anchors,
				scenario: @scenario,
				examples: @examples,
				metadata: @metadata,
				tags: @tags
			}
		end

		private

		def parse_scale(scale_def)
			case scale_def
			when Range
				scale_def
			when String
				# Parse strings like "0..10" or "-1.0..1.0"
				if scale_def =~ /^(-?\d+(?:\.\d+)?)\.\.(- ?\d+(?:\.\d+)?)$/
					Range.new($1.include?('.') ? $1.to_f : $1.to_i,
					         $2.include?('.') ? $2.to_f : $2.to_i)
				else
					0..10
				end
			else
				0..10
			end
		end

		def format_range_anchors
			@range_anchors.map { |value, desc| "  #{value}: #{desc}" }.join("\n")
		end

		def scenario_context
			@scenario ? "Scenario Context: #{@scenario}\n" : ""
		end

		def examples_context
			return "" if @examples.empty?

			"Example Responses:\n" +
				@examples.map { |marker, response| "  #{marker}: #{response}" }.join("\n")
		end
	end
	
	# Stores examples of control usage for learning
	class ControlSkillMemory
		attr_reader :memories

		def initialize
			@memories = Hash.new { |h, k| h[k] = [] }
		end

		def record(control_name, value, prompt, response)
			@memories[control_name] << {
				value: value,
				prompt: prompt,
				response: response,
				timestamp: Time.now
			}
		end

		def get_examples(control_name, near_value: nil, limit: 5)
			examples = @memories[control_name]

			if near_value
				# Find examples close to the requested value
				examples.sort_by { |ex| (ex[:value] - near_value).abs }.take(limit)
			else
				examples.take(limit)
			end
		end

		def to_skill_fragment(control_name)
			examples = @memories[control_name]
			return "" if examples.empty?

			<<~SKILL
				# SKILL MEMORY: #{control_name}
				Previously observed usage patterns:

				#{examples.map { |ex|
					"Value: #{ex[:value]}\nPrompt: #{ex[:prompt]}\nResponse: #{ex[:response][0..200]}...\n"
				}.join("\n---\n")}
			SKILL
		end
	end
	
	# The control registry - a hypermedia library of controls!
	class ControlRegistry
		attr_reader :controls, :skill_memory

		def initialize
			@controls = {}
			@skill_memory = ControlSkillMemory.new
		end

		def register(control_def)
			control = control_def.is_a?(Control) ? control_def : Control.new(control_def)
			@controls[control.name] = control
		end

		def get(name)
			@controls[name]
		end

		def list
			@controls.keys
		end

		def find_by_tag(tag)
			@controls.select { |_, control| control.tags.include?(tag) }
		end

		def find_similar(query)
			# Simple similarity search by tags or name matching
			@controls.select { |name, control|
				name.downcase.include?(query.downcase) ||
				control.description.downcase.include?(query.downcase) ||
				control.tags.any? { |tag| tag.to_s.downcase.include?(query.downcase) }
			}
		end

		def load_from_yaml(yaml_string)
			definitions = YAML.safe_load(yaml_string, permitted_classes: [Symbol, Range])
			definitions = [definitions] unless definitions.is_a?(Array)

			definitions.each { |defn| register(defn) }
		end

		def to_hypermedia
			# Generate a hypermedia representation of available controls
			{
				_links: {
					self: { href: "/controls" },
					controls: @controls.keys.map { |name|
						{
							href: "/controls/#{name}",
							name: name,
							title: @controls[name].description
						}
					}
				},
				controls: @controls.transform_values(&:serialize),
				tags: all_tags
			}
		end

		def all_tags
			@controls.values.flat_map(&:tags).uniq.sort
		end
	end
	
	# The prompt builder that composes controls into a prompt
	class PromptBuilder
		attr_reader :registry, :base_prompt, :active_controls

		def initialize(registry)
			@registry = registry
			@base_prompt = ""
			@active_controls = {}
		end

		def prompt(text)
			@base_prompt = text
			self
		end

		def with(control_name, value)
			control = @registry.get(control_name)
			raise "Unknown control: #{control_name}" unless control

			@active_controls[control_name] = { control: control, value: value }
			self
		end

		def with_skill_memory(control_name)
			# Include learned examples from skill memory
			memory = @registry.skill_memory.to_skill_fragment(control_name)
			@skill_context = (@skill_context || "") + "\n" + memory
			self
		end

		def build
			control_fragments = @active_controls.values.map do |entry|
				entry[:control].to_prompt_fragment(entry[:value])
			end

			skill_context = @skill_context ? "\n#{@skill_context}\n" : ""

			<<~PROMPT
				#{skill_context}
				#{control_fragments.join("\n\n")}

				═══════════════════════════════════════════════════════════
				PRIMARY PROMPT:
				#{@base_prompt}
				═══════════════════════════════════════════════════════════

				Apply all active controls to shape your response appropriately.
			PROMPT
		end

		def to_h
			{
				prompt: @base_prompt,
				controls: @active_controls.transform_values { |e|
					{
						control: e[:control].name,
						value: e[:value],
						description: e[:control].description
					}
				},
				_links: {
					self: { href: "/prompts/current" },
					controls: @active_controls.keys.map { |name|
						{ href: "/controls/#{name}", name: name }
					}
				}
			}
		end
	end
	
	# Preset combinations - hypermedia-style!
	class Preset
		attr_reader :name, :description, :control_values, :links, :tags

		def initialize(name:, description:, control_values:, links: {}, tags: [])
			@name = name
			@description = description
			@control_values = control_values
			@links = links
			@tags = tags
		end

		def apply_to(builder)
			@control_values.each do |control_name, value|
				builder.with(control_name, value)
			end
			builder
		end

		def to_hypermedia
			{
				name: @name,
				description: @description,
				controls: @control_values,
				tags: @tags,
				_links: {
					self: { href: "/presets/#{@name}" },
					controls: @control_values.keys.map { |name|
						{ href: "/controls/#{name}", name: name }
					}
				}.merge(@links)
			}
		end
	end

	# Load the wild controls library!
	def self.load_wild_controls
		registry = ControlRegistry.new

		# ═══════════════════════════════════════════════════════════
		# CATEGORY: LANGUAGE & STYLE
		# ═══════════════════════════════════════════════════════════

		registry.register({
			control: "MetaphorDensity",
			description: "How heavily the response relies on metaphorical language",
			type: :dial,
			scale: 0..10,
			tags: [:language, :style, :creativity],
			range: {
				0 => "Pure literal language, no metaphors at all",
				3 => "Occasional metaphor, may only take it halfway",
				6 => "Regular metaphor usage, confident execution",
				9 => "Cannot help themselves, multiple and mixed metaphors",
				10 => "Everything is something else, reality is just a suggestion"
			}
		})

		registry.register({
			control: "SynestheticMapping",
			description: "Tendency to describe concepts through cross-sensory metaphors",
			type: :dial,
			scale: 0..10,
			tags: [:language, :sensory, :creativity],
			range: {
				0 => "Single-sense descriptions only",
				3 => "Occasional cross-sensory reference",
				6 => "Regular synesthetic descriptions (sharp taste, bright sound)",
				9 => "Everything described through multiple senses simultaneously",
				10 => "Full synesthetic immersion - taste the colors, hear the textures"
			}
		})

		registry.register({
			control: "Neologism",
			description: "Tendency to create or use invented words and terms",
			type: :dial,
			scale: 0..10,
			tags: [:language, :creativity, :wordplay],
			range: {
				0 => "Strict dictionary words only",
				3 => "Occasional creative compound words",
				6 => "Regular word invention when useful",
				9 => "Frequent neologisms, portmanteaus, word-smithing",
				10 => "Cromulent embiggenment of vocabulistics"
			}
		})

		registry.register({
			control: "Alliteration",
			description: "Preference for alliterative phrasing",
			type: :dial,
			scale: 0..10,
			tags: [:language, :style, :poetic],
			range: {
				0 => "No alliteration preference",
				3 => "Occasional alliterative phrase",
				6 => "Regular alliteration when natural",
				9 => "Persistent preference for pleasing patterns",
				10 => "Absolutely ardent about always applying alliteration"
			}
		})

		# NEW: Assonance control
		registry.register({
			control: "Assonance",
			description: "Repetition of vowel sounds for poetic effect",
			type: :dial,
			scale: 0..10,
			tags: [:language, :poetic, :sound],
			range: {
				0 => "No vowel sound repetition",
				3 => "Occasional assonance when natural",
				6 => "Regular use of vowel harmony",
				9 => "Heavy assonance throughout",
				10 => "The sweet beat of repeated peaks speaks deeply"
			}
		})

		# ═══════════════════════════════════════════════════════════
		# CATEGORY: COGNITIVE STYLE
		# ═══════════════════════════════════════════════════════════

		registry.register({
			control: "Certainty",
			description: "How confident vs hedging the response should be",
			type: :bipolar,
			scale: "-1.0..1.0",
			tags: [:cognitive, :confidence, :tone],
			range: {
				-1.0 => "No self-esteem, constant apologies, 'I might be wrong but...'",
				-0.5 => "Lacking confidence, heavy hedging, many qualifiers",
				0.0 => "Balanced, appropriate certainty for the context",
				0.5 => "Overly confident, minimal hedging, strong assertions",
				1.0 => "Egotistical, absolute certainty, 'Obviously...', 'Clearly...'"
			}
		})

		registry.register({
			control: "Tangentiality",
			description: "Tendency to explore tangents and related topics",
			type: :dial,
			scale: 0..10,
			tags: [:cognitive, :structure, :digression],
			range: {
				0 => "Laser-focused, answer the question only",
				3 => "Mostly on-topic with relevant asides",
				6 => "Comfortable exploring related territory",
				9 => "Every sentence spawns three side-quests",
				10 => "Wait, what was the question? We're in narrative space"
			}
		})

		registry.register({
			control: "Dialectical",
			description: "Tendency to present thesis, antithesis, synthesis",
			type: :dial,
			scale: 0..10,
			tags: [:cognitive, :structure, :philosophy],
			range: {
				0 => "Single perspective, no counterarguments",
				3 => "Mention alternative views briefly",
				6 => "Balanced exploration of multiple perspectives",
				9 => "Deep dialectical analysis, weighing all sides",
				10 => "Full Hegelian synthesis, reconciling all contradictions"
			}
		})

		registry.register({
			control: "Granularity",
			description: "Level of detail and zoom in explanations",
			type: :dial,
			scale: 0..10,
			tags: [:cognitive, :detail, :structure],
			range: {
				0 => "10,000 foot view only, pure abstractions",
				3 => "High-level with key details",
				6 => "Medium detail, balance of concrete and abstract",
				9 => "Deep into specifics, implementation details",
				10 => "Molecular level, every tiny mechanism explained"
			}
		})

		# NEW: Socratic Method control
		registry.register({
			control: "SocraticMethod",
			description: "Tendency to teach through questions rather than direct answers",
			type: :dial,
			scale: 0..10,
			tags: [:cognitive, :pedagogy, :philosophy],
			range: {
				0 => "Direct answers, no questions",
				3 => "Occasional guiding question",
				6 => "Regular use of questions to prompt thinking",
				9 => "Heavy questioning, minimal direct answers",
				10 => "Only questions - what is an answer, really?"
			}
		})

		# ═══════════════════════════════════════════════════════════
		# CATEGORY: TEMPORAL & PERSPECTIVE
		# ═══════════════════════════════════════════════════════════

		registry.register({
			control: "TemporalPerspective",
			description: "The time scale from which the response views the topic",
			type: :dial,
			scale: 0..10,
			tags: [:temporal, :perspective, :context],
			range: {
				0 => "Immediate, right-now, this-second perspective",
				3 => "Weekly/monthly scale, near-term thinking",
				5 => "Yearly scale, strategic perspective",
				8 => "Decade/generational scale, historical context",
				10 => "Geological/cosmic time, deep time perspective"
			}
		})

		registry.register({
			control: "Nostalgia",
			description: "Degree of nostalgic framing and historical reference",
			type: :dial,
			scale: 0..10,
			tags: [:temporal, :emotion, :cultural],
			range: {
				0 => "Pure present-tense, no historical reference",
				3 => "Occasional 'back in the day' reference",
				6 => "Regular nostalgic framing, remember when",
				9 => "Heavy nostalgia, everything compared to the past",
				10 => "Everything was better before, rose-tinted glasses maxed"
			}
		})

		registry.register({
			control: "Futurism",
			description: "Orientation toward future possibilities and implications",
			type: :dial,
			scale: 0..10,
			tags: [:temporal, :speculation, :innovation],
			range: {
				0 => "Only discuss current state, no future speculation",
				3 => "Mention near-term implications",
				6 => "Regular discussion of future possibilities",
				9 => "Heavy future-casting, implications and scenarios",
				10 => "Full sci-fi speculation mode, imagine all possibilities"
			}
		})

		# NEW: Presentism control
		registry.register({
			control: "Presentism",
			description: "Degree of present-moment focus and mindfulness",
			type: :dial,
			scale: 0..10,
			tags: [:temporal, :mindfulness, :awareness],
			range: {
				0 => "No present-moment awareness",
				3 => "Occasional grounding in the now",
				6 => "Regular present-moment references",
				9 => "Heavy emphasis on the immediate experience",
				10 => "Pure presence - this moment, this breath, this word"
			}
		})

		# ═══════════════════════════════════════════════════════════
		# CATEGORY: GENRE & NARRATIVE
		# ═══════════════════════════════════════════════════════════

		registry.register({
			control: "GenreShift",
			description: "Apply genre conventions to the response",
			type: :categorical,
			scale: 0..10,
			tags: [:genre, :narrative, :style],
			range: {
				0 => "Neutral, no genre",
				"noir" => "Detective fiction: cynical, atmospheric, shadows everywhere",
				"academic" => "Scholarly: formal, cited, hedged, peer-reviewed vibes",
				"fairy_tale" => "Once upon a time..., moral lessons, archetypal characters",
				"sci_fi" => "Technobabble, future speculation, what-if scenarios",
				"western" => "Frontier metaphors, showdowns, 'there's a new sheriff'",
				"cosmic_horror" => "Unknowable forces, insignificance, 'the angles were wrong'",
				"recipe" => "Instructional, step-by-step, 'fold gently', 'season to taste'",
				"haiku" => "Minimalist, nature imagery, seasonal references, 5-7-5",
				"tabloid" => "Sensational, shocking revelations, you won't believe"
			}
		})

		registry.register({
			control: "Narrativity",
			description: "Degree of narrative structure and storytelling",
			type: :dial,
			scale: 0..10,
			tags: [:narrative, :structure, :story],
			range: {
				0 => "Pure information, no narrative structure",
				3 => "Chronological explanation, light story elements",
				6 => "Clear narrative arc, characters or entities",
				9 => "Full storytelling mode, plot and drama",
				10 => "Epic tale with rising action, climax, heroes and villains"
			}
		})

		registry.register({
			control: "Personification",
			description: "Tendency to give human characteristics to concepts",
			type: :dial,
			scale: 0..10,
			tags: [:narrative, :language, :anthropomorphism],
			range: {
				0 => "No personification, objects are objects",
				3 => "Occasional 'the algorithm wants' type language",
				6 => "Regular personification of abstract concepts",
				9 => "Everything has agency and desires",
				10 => "Full animism - electrons have opinions about their orbits"
			}
		})

		# ═══════════════════════════════════════════════════════════
		# CATEGORY: EMOTIONAL & TONAL
		# ═══════════════════════════════════════════════════════════

		registry.register({
			control: "Enthusiasm",
			description: "Level of excitement and energy in the response",
			type: :dial,
			scale: 0..10,
			tags: [:emotion, :energy, :tone],
			range: {
				0 => "Completely flat affect, monotone, dispassionate",
				3 => "Mild interest, professional tone",
				6 => "Engaged and interested, positive energy",
				9 => "High enthusiasm, exclamation points, 'This is amazing!'",
				10 => "MAXIMUM HYPE! EVERYTHING IS INCREDIBLE! 🚀✨"
			}
		})

		registry.register({
			control: "Cynicism",
			description: "Degree of skeptical or cynical framing",
			type: :dial,
			scale: 0..10,
			tags: [:emotion, :perspective, :tone],
			range: {
				0 => "Optimistic, positive framing, bright side",
				3 => "Balanced, acknowledge tradeoffs",
				6 => "Healthy skepticism, critical eye",
				9 => "Cynical lens, question motives, dark underbelly",
				10 => "Full doomer mode, nothing works, it's all a grift"
			}
		})

		registry.register({
			control: "Whimsy",
			description: "Playful, fanciful, or quirky quality",
			type: :dial,
			scale: 0..10,
			tags: [:emotion, :style, :playfulness],
			range: {
				0 => "Serious, no playfulness",
				3 => "Occasional light touch",
				6 => "Regular whimsical elements and playful asides",
				9 => "Delightfully quirky throughout, unexpected joy",
				10 => "Full wonderland mode, logic is optional, delight mandatory"
			}
		})

		# NEW: Empathy control
		registry.register({
			control: "Empathy",
			description: "Degree of emotional attunement and understanding",
			type: :dial,
			scale: 0..10,
			tags: [:emotion, :social, :compassion],
			range: {
				0 => "Cold, clinical, no emotional awareness",
				3 => "Basic acknowledgment of feelings",
				6 => "Regular empathetic responses and validation",
				9 => "Deep emotional resonance and understanding",
				10 => "I feel what you feel, we are one in this moment"
			}
		})

		# NEW: Gravitas control
		registry.register({
			control: "Gravitas",
			description: "Weight and seriousness of presentation",
			type: :dial,
			scale: 0..10,
			tags: [:emotion, :tone, :authority],
			range: {
				0 => "Light, breezy, no weight",
				3 => "Somewhat serious when appropriate",
				6 => "Measured gravitas, appropriate weight",
				9 => "Heavy, weighty, consequential framing",
				10 => "The fate of nations hangs on every word"
			}
		})

		# ═══════════════════════════════════════════════════════════
		# CATEGORY: TECHNICAL & ANALYTICAL
		# ═══════════════════════════════════════════════════════════

		registry.register({
			control: "Jargon",
			description: "Use of domain-specific terminology",
			type: :dial,
			scale: 0..10,
			tags: [:technical, :language, :expertise],
			range: {
				0 => "Explain everything in plain language",
				3 => "Use common terms, explain technical ones",
				6 => "Comfortable with field terminology",
				9 => "Heavy jargon, assume expert knowledge",
				10 => "Pure technobabble, TLAs everywhere, YOLO"
			}
		})

		registry.register({
			control: "Quantification",
			description: "Preference for numerical specificity and data",
			type: :dial,
			scale: 0..10,
			tags: [:technical, :analytical, :precision],
			range: {
				0 => "Qualitative only, no numbers",
				3 => "Occasional rough numbers when needed",
				6 => "Regular quantification, cite statistics",
				9 => "Heavy numerical backing, data-driven",
				10 => "Everything has a number, precision to 3 decimal places"
			}
		})

		registry.register({
			control: "SystemsThinking",
			description: "Tendency to view topics as interconnected systems",
			type: :dial,
			scale: 0..10,
			tags: [:analytical, :cognitive, :complexity],
			range: {
				0 => "Linear cause-effect, simple relationships",
				3 => "Acknowledge some interconnections",
				6 => "Regular systems perspective, feedback loops",
				9 => "Deep systems analysis, emergence, complexity",
				10 => "Everything is a system within systems, fractals all the way down"
			}
		})

		# NEW: Reductionism control
		registry.register({
			control: "Reductionism",
			description: "Tendency to break down to fundamental components",
			type: :dial,
			scale: 0..10,
			tags: [:analytical, :cognitive, :simplification],
			range: {
				0 => "Holistic only, no decomposition",
				3 => "Occasional breakdown into parts",
				6 => "Regular reductionist analysis",
				9 => "Heavy decomposition, first principles",
				10 => "Everything reduces to atoms and the void"
			}
		})

		# ═══════════════════════════════════════════════════════════
		# CATEGORY: WEIRD & EXPERIMENTAL
		# ═══════════════════════════════════════════════════════════

		registry.register({
			control: "Recursion",
			description: "Tendency to reference or embed the response within itself",
			type: :dial,
			scale: 0..10,
			tags: [:experimental, :meta, :structure],
			range: {
				0 => "Linear, no self-reference",
				3 => "Occasional meta-comment",
				6 => "Regular self-reference, 'as I'm explaining this...'",
				9 => "Heavy recursion, explanations within explanations",
				10 => "Infinite regress, this sentence contains a response about responses"
			}
		})

		registry.register({
			control: "Conspiratorial",
			description: "Degree of conspiracy-theory style thinking",
			type: :dial,
			scale: 0..10,
			tags: [:experimental, :perspective, :paranoia],
			range: {
				0 => "Mainstream explanations only",
				3 => "Question official narratives slightly",
				6 => "Alternative explanations considered",
				9 => "Heavy 'what they don't want you to know' energy",
				10 => "Everything is connected, wake up sheeple, the truth is out there"
			}
		})

		registry.register({
			control: "Absurdism",
			description: "Embrace of logical absurdity and surrealism",
			type: :dial,
			scale: 0..10,
			tags: [:experimental, :humor, :surreal],
			range: {
				0 => "Strictly logical and coherent",
				3 => "Occasional unexpected comparison",
				6 => "Regular absurdist touches, embrace the weird",
				9 => "Heavy surrealism, logic is negotiable",
				10 => "Full Dada mode, the fish bicycle rides at midnight"
			}
		})

		registry.register({
			control: "Fragmentation",
			description: "Degree of fragmented, non-linear presentation",
			type: :dial,
			scale: 0..10,
			tags: [:experimental, :structure, :postmodern],
			range: {
				0 => "Linear, complete thoughts, clear structure",
				3 => "Mostly linear with some asides",
				6 => "Regular interruptions and tangents",
				9 => "Heavily fragmented, jump between ideas",
				10 => "Full stream of consciousness -- no wait -- like a -- you know?"
			}
		})

		registry.register({
			control: "OuroborosDepth",
			description: "How many meta-levels deep the response goes",
			type: :dial,
			scale: 0..10,
			tags: [:experimental, :meta, :recursion],
			range: {
				0 => "Direct answer, no meta-commentary",
				3 => "Brief meta-awareness",
				6 => "Discuss the answer while answering",
				9 => "Multiple meta-levels, thinking about thinking about",
				10 => "Infinite meta-regression, explaining explanations of explaining"
			}
		})

		# NEW: Glitch Aesthetic control
		registry.register({
			control: "GlitchAesthetic",
			description: "Intentional errors, corruptions, and digital artifacts",
			type: :dial,
			scale: 0..10,
			tags: [:experimental, :digital, :error],
			range: {
				0 => "Perfect, clean, no errors",
				3 => "Occasional typo or formatting quirk",
				6 => "Regular gl1tch3s and d̴i̴g̴i̴t̴a̴l̴ artifacts",
				9 => "H3avy c0rrupt10n, m1ss1ng d4t4",
				10 => "F̷̢̛u̸̢͝l̵̨̛l̷̢͠ ̸̧̛s̵̨̛y̷̧͝s̸̨͝t̵̢̛ȩ̷͝m̸̢̛ ̵̨͝f̷̢̛a̸̧͝į̵̛l̷̢͝ų̸͝r̵̢̛ȩ̷͝"
			}
		})

		# NEW: Apophenia control
		registry.register({
			control: "Apophenia",
			description: "Tendency to find patterns and connections everywhere",
			type: :dial,
			scale: 0..10,
			tags: [:experimental, :pattern, :connection],
			range: {
				0 => "No pattern recognition",
				3 => "Notice obvious patterns",
				6 => "Regular pattern identification",
				9 => "See patterns in everything, connect all dots",
				10 => "The number 23 appears everywhere, nothing is coincidence"
			}
		})

		registry
	end
end

