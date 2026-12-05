module WritersRoom; end # outer shell for compact namespacing (LFB-350)
# PresetResolver - Model presets and groupings
#
# Resolves preset names to groups of models based on:
# - Price tiers (luxury, high_end, mid_tier, low_cost, cheap, free)
# - Capabilities (reasoning, vision, coding, etc)
# - Modalities (text, image, audio, video)
#
# Usage:
#   PresetResolver.resolve(:luxury_model)
#   # => ["anthropic/claude-4.1-opus", "openai/gpt-5.0"]
#
#   PresetResolver.resolve(:cheap_model)
#   # => ["anthropic/claude-4.5-haiku", "google/gemini-2.0-flash-exp"]

module WritersRoom::LLMKit
	class PresetResolver
		# Price tier thresholds (cost per million tokens)
		PRICE_TIERS = {
			luxury: { min: 15.0, max: Float::INFINITY },      # Top 10% - Opus, GPT-5
			high_end: { min: 5.0, max: 15.0 },                # Next 20% - Sonnet, GPT-4
			mid_tier: { min: 1.0, max: 5.0 },                 # Middle 30% - Most models
			low_cost: { min: 0.1, max: 1.0 },                 # Lower 20% - Haiku, Flash
			cheap: { min: 0.01, max: 0.1 },                   # Bottom 20% - Very cheap
			free: { min: 0.0, max: 0.01 }                     # Free tier models
		}.freeze

		# Preset definitions
		PRESETS = {
			# Default configurations leveraging new free/cheap tiers
			default: [:or_free, :gpt_4o_mini],
			backup: [:sonnet, :gemini_pro_25],
			fallback: [:opus, :llama_33_70b_free],
			local: [:qwen3_coder_free, :llama_local],

			# Price-based presets
			luxury_model: :luxury,
			high_end_model: :high_end,
			mid_tier_model: :mid_tier,
			low_cost_model: :low_cost,
			cheap_model: :cheap,
			free_model: :free,

			# Reasoning models
			high_reasoning: [:deepseek_r1, :nemotron_reasoning_free, :liquid_thinking_free],
			mid_reasoning: [:sonnet, :gpt_4o, :gemini_pro_25],
			low_reasoning: [:haiku, :gemini_flash_25, :llama_33_70b_free],

			# Generative models by modality
			text_gen: [:gpt_oss_120b, :llama_33_70b_free, :gemma_26b],
			img_gen: [:dalle3, :midjourney, :stable_diffusion],
			vid_gen: [:runway, :pika],

			# Specialized models
			embed_models: [:embed_large, :embed_small, :embed_ada],
			tts_models: [:openai_tts, :elevenlabs],
			stt_models: [:whisper, :deepgram],

			# New & Updated Capabilities
			vision: [:nemotron_vl_free, :llama_32_vision, :qwen_vl],
			role_playing: [:hermes_405b_free, :llama_33_70b_free, :nemotron_super_free],
			coding: [:qwen3_coder_free, :laguna_coder_free, :deepseek_coder],

			# Multi-model groups for specific use cases
			agentic: [:nemotron_35_free, :owl_alpha, :gpt_oss_120b, :gpt_oss_20b],
			creative_writing: [:nemotron_35_free, :nemotron_super_free, :sonnet, :haiku],
			lyrics: [:nemotron_35_free, :nemotron_super_free, :sonnet],
			prompts: [:nemotron_35_free, :nemotron_super_free, :haiku],
			assistant: [:nemotron_35_free, :gpt_oss_120b, :sonnet],
			data_analysis: [:deepseek_r1, :sonnet, :gpt_oss_120b],
			speed: [:deepseek_v4_flash, :gemini_flash_25, :gpt_4o_mini]
		}.freeze

		class << self
			# Resolve a preset to array of model references
			def resolve(preset_name)
				preset_sym = preset_name.to_s.downcase.to_sym

				# Check if it's a defined preset
				if PRESETS.key?(preset_sym)
					value = PRESETS[preset_sym]
					
					# If it's a price tier symbol, resolve by price
					if value.is_a?(Symbol) && PRICE_TIERS.key?(value)
						return models_by_price_tier(value)
					end
					
					# If it's an array, resolve each reference
					if value.is_a?(Array)
						return value.map { |ref| ModelResolver.resolve(ref) }.compact
					end
					
					# Single model reference
					resolved = ModelResolver.resolve(value)
					return [resolved].compact if resolved
				end

				# Try to resolve as price tier directly
				if PRICE_TIERS.key?(preset_sym)
					return models_by_price_tier(preset_sym)
				end

				# Try to resolve as capability tag
				models_by_capability(preset_sym)
			end

			# Get models by price tier
			def models_by_price_tier(tier)
				return [] unless defined?(Model)
				return [] unless PRICE_TIERS.key?(tier)

				tier_range = PRICE_TIERS[tier]
				
				Model.where.not(pricing: nil)
					.select { |m| 
						cost = m.cost_per_million_input || 0
						cost >= tier_range[:min] && cost < tier_range[:max]
					}
					.sort_by { |m| m.cost_per_million_input || 0 }
					.map(&:display_name)
			end

			# Get models by capability tag
			def models_by_capability(capability)
				return [] unless defined?(Model)

				Model.by_capability(capability.to_s)
					.limit(5)
					.map(&:display_name)
			end

			# Get models by modality
			def models_by_modality(modality)
				return [] unless defined?(Model)

				Model.by_modality(modality.to_s)
					.limit(5)
					.map(&:display_name)
			end

			# Get models by provider
			def models_by_provider(provider)
				return [] unless defined?(Model)

				Model.by_provider(provider.to_s)
					.limit(10)
					.map(&:display_name)
			end

			# List all available presets
			def available_presets
				PRESETS.keys
			end

			# Get preset description
			def describe(preset_name)
				preset_sym = preset_name.to_s.downcase.to_sym
				models = resolve(preset_sym)
				
				{
					name: preset_name,
					models: models,
					count: models.size,
					description: preset_description(preset_sym)
				}
			end

			private

			def preset_description(preset_sym)
				case preset_sym
				when :luxury_model
					"Top 10% most expensive models - highest quality"
				when :high_end_model
					"Premium models - excellent quality, higher cost"
				when :mid_tier_model
					"Balanced models - good quality, reasonable cost"
				when :low_cost_model
					"Budget-friendly models - decent quality, low cost"
				when :cheap_model
					"Very cheap models - basic quality, minimal cost"
				when :free_model
					"Free tier models - limited but free"
				when :high_reasoning
					"Models with strongest reasoning capabilities"
				when :coding
					"Models optimized for code generation"
				when :creative_writing
					"Models best for creative and narrative writing"
				when :agentic
					"Fast, capable models for agentic workflows"
				else
					"Custom preset: #{preset_sym}"
				end
			end
		end
	end
end
