module WritersRoom; end # outer shell for compact namespacing (LFB-350)
# LLMKit - Flexible LLM model resolution and configuration
#
# Provides fuzzy model search, price tier filtering, and easy model selection
# for AI-enabled classes.
#
# Usage:
#   class MyAIBot
#     include LLMKit
#     
#     primary_llm :claude_45_sonnet
#     fallback_llm :gemini_flash_25
#     local_llm :qwen25
#   end
#
#   bot = MyAIBot.new
#   bot.resolve_llm(:primary) # => "anthropic/claude-4.5-sonnet"

require_relative "llm_kit/services/model_resolver"
require_relative "llm_kit/services/preset_resolver"

module WritersRoom::LLMKit
	extend ActiveSupport::Concern

	included do
		class_attribute :_primary_llm, default: []
		class_attribute :_backup_llm, default: []
		class_attribute :_fallback_llm, default: []
		class_attribute :_local_llm, default: []
		class_attribute :_default_llm, default: []
		class_attribute :_multi_llm, default: []
		class_attribute :_model_source, default: :openrouter
		class_attribute :_llm_preset, default: nil
		
		# Modality-specific models
		class_attribute :_text_model, default: nil
		class_attribute :_tts_model, default: nil
		class_attribute :_stt_model, default: nil
		class_attribute :_image_model, default: nil
		class_attribute :_video_model, default: nil
		class_attribute :_embed_model, default: nil
	end

	class_methods do
		# Set model source (openrouter, bedrock, openai, etc)
		def source_models_from(source)
			self._model_source = source
		end

		# Primary LLM configuration
		def primary_llm(*models)
			self._primary_llm = models.flatten
		end

		def backup_llm(*models)
			self._backup_llm = models.flatten
		end

		def fallback_llm(*models)
			self._fallback_llm = models.flatten
		end

		def local_llm(*models)
			self._local_llm = models.flatten
		end

		def default_llm(*models)
			self._default_llm = models.flatten
		end

		# Multi-model configuration
		def multi_llm(*models)
			self._multi_llm = models.flatten
		end

		# Modality-specific models
		def text_model(model)
			self._text_model = model
		end

		def tts_model(model)
			self._tts_model = model
		end

		def stt_model(model)
			self._stt_model = model
		end

		def image_model(model)
			self._image_model = model
		end

		def video_model(model)
			self._video_model = model
		end

		def embed_model(model)
			self._embed_model = model
		end

		# Preset configuration
		def llm_preset(preset_name)
			self._llm_preset = preset_name
		end
	end

	# Instance methods for model resolution

	# Resolve a model reference to actual provider/model string
	def resolve_llm(type = :primary, options = {})
		models = case type
		when :primary then _primary_llm
		when :backup then _backup_llm
		when :fallback then _fallback_llm
		when :local then _local_llm
		when :default then _default_llm
		when :text then [_text_model].compact
		when :tts then [_tts_model].compact
		when :stt then [_stt_model].compact
		when :image then [_image_model].compact
		when :video then [_video_model].compact
		when :embed then [_embed_model].compact
		else
			# Try to resolve as preset or direct reference
			[type]
		end

		# If preset is configured, use it
		if _llm_preset && models.empty?
			models = PresetResolver.resolve(_llm_preset)
		end

		# Try to resolve each model in order
		models.each do |model_ref|
			resolved = ModelResolver.resolve(model_ref, source: _model_source)
			return resolved if resolved
		end

		# Fall back to default if nothing resolved
		if type != :default && _default_llm.any?
			return resolve_llm(:default, options)
		end

		# Last resort: SavvyOpenrouter default (VAMP) or RubyLLM default
		if defined?(::SavvyOpenrouter) && ::SavvyOpenrouter.respond_to?(:configuration)
			so_model = ::SavvyOpenrouter.configuration&.default_model
			return so_model if so_model && !so_model.to_s.empty?
		end
		return RubyLLM.configuration.default_model if defined?(::RubyLLM) && ::RubyLLM.respond_to?(:configuration)

		"nvidia/nemotron-3-ultra-550b-a55b:free"
	end

	# Get all configured models as a hash
	def llm_config_summary
		{
			source: _model_source,
			primary: _primary_llm,
			backup: _backup_llm,
			fallback: _fallback_llm,
			local: _local_llm,
			default: _default_llm,
			multi: _multi_llm,
			preset: _llm_preset,
			modalities: {
				text: _text_model,
				tts: _tts_model,
				stt: _stt_model,
				image: _image_model,
				video: _video_model,
				embed: _embed_model
			}
		}
	end
end
