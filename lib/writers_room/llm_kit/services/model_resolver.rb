module WritersRoom; end # outer shell for compact namespacing (LFB-350)
# ModelResolver - Fuzzy model name resolution
#
# Resolves friendly model references like :claude_45_sonnet to actual
# provider/model strings like "anthropic/claude-4.5-sonnet"
#
# Usage:
#   ModelResolver.resolve(:claude_45_sonnet)
#   # => "anthropic/claude-4.5-sonnet"
#
#   ModelResolver.resolve(:gpt_41)
#   # => "openai/gpt-4.1"

module WritersRoom::LLMKit
  class ModelResolver
    # Common model aliases and their actual names
    ALIASES = {
      # Anthropic
      claude_35_sonnet: "anthropic/claude-3.5-sonnet",
      claude_35_haiku: "anthropic/claude-3.5-haiku",
      claude_3_opus: "anthropic/claude-3-opus",
      sonnet: "anthropic/claude-3.5-sonnet",
      haiku: "anthropic/claude-3.5-haiku",
      opus: "anthropic/claude-3-opus",

      # Future Claude models (may not exist yet)
      claude_45_sonnet: "anthropic/claude-sonnet-4-5",
      claude_45_haiku: "anthropic/claude-haiku-4-5",
      claude_41_opus: "anthropic/claude-opus-4-1",

      # OpenAI (Including new OSS Free tiers)
      gpt_4o: "openai/gpt-4o",
      gpt_4o_mini: "openai/gpt-4o-mini",
      gpt_oss_120b: "openai/gpt-oss-120b:free",
      gpt_oss_20b: "openai/gpt-oss-20b:free",
      gpt_50: "openai/gpt-5.0",
      gpt_41: "openai/gpt-4.1",
      gpt_40: "openai/gpt-4.0",
      gpt4: "openai/gpt-4",
      gpt_35_turbo: "openai/gpt-3.5-turbo",
      chatgpt: "openai/gpt-4",

      # Google
      gemini_flash_25: "google/gemini-2.5-flash-exp",
      gemini_flash_20: "google/gemini-2.0-flash-exp",
      gemini_pro_25: "google/gemini-2.5-pro-exp",
      gemini_pro_20: "google/gemini-2.0-pro-exp",
      gemini_flash: "google/gemini-2.0-flash-exp",
      gemini_pro: "google/gemini-2.0-pro-exp",
      gemma_26b: "google/gemma-4-26b-a4b-it:free",

      # Meta Llama
      llama_33_70b_free: "meta-llama/llama-3.3-70b-instruct:free",
      llama_32_vision: "meta-llama/llama-3.2-90b-vision-instruct",
      hermes_405b_free: "nousresearch/hermes-3-llama-3.1-405b:free",
      llama_31: "meta-llama/llama-3.1-405b-instruct",
      llama_32: "meta-llama/llama-3.2-90b-vision-instruct",
      llama_405b: "meta-llama/llama-3.1-405b-instruct",
      llama_70b: "meta-llama/llama-3.1-70b-instruct",

      # xAI Grok
      grok_coder_fast: "x-ai/grok-coder-fast",
      grok_2: "x-ai/grok-2",
      grok: "x-ai/grok-2",

      # NVIDIA / Nemotron
      nemotron_35_free: "nvidia/nemotron-3.5-super-vl:free",
      nemotron_super_free: "nvidia/nemotron-3-super-120b-a12b:free",
      nemotron_vl_free: "nvidia/nemotron-nano-12b-v2-vl:free",
      nemotron_reasoning_free: "nvidia/nemotron-nano-omni-30b-a3b-reasoning:free",

      # Qwen
      qwen3_coder_free: "qwen/qwen3-coder:free",
      qwen_vl: "qwen/qwen-2.5-vl-72b-instruct",

      # DeepSeek
      deepseek_r1: "deepseek/deepseek-r1",
      deepseek_v4_flash: "deepseek/deepseek-v4-flash",
      deepseek_coder: "deepseek/deepseek-coder",

      # Poolside / Liquid
      laguna_coder_free: "poolside/laguna-xs.2:free",
      liquid_thinking_free: "liquid/lfm-2.5-1.2b-thinking:free",

      # OpenRouter Auto-Routers
      or_free: "openrouter/free",
      owl_alpha: "openrouter/owl-alpha",

      # Local models (Ollama)
      qwen25: "ollama/qwen2.5-coder:latest",
      qwen25_coder: "ollama/qwen2.5-coder:latest",
      llama_local: "ollama/llama3.1:latest",

      # Embedding models
      embed_small: "text-embedding-3-small",
      embed_large: "text-embedding-3-large",
      embed_ada: "text-embedding-ada-002"
    }.freeze

    class << self
      # Resolve a model reference to actual provider/model string
      def resolve(model_ref, source: :openrouter)
        return nil if model_ref.nil?

        # If already a string with provider, return as-is
        return model_ref if model_ref.is_a?(String) && model_ref.include?("/")

        # Convert to symbol for lookup
        ref_sym = model_ref.to_s.downcase.gsub(/[^a-z0-9_]/, "_").to_sym

        # Try direct alias lookup
        if ALIASES.key?(ref_sym)
          return format_for_source(ALIASES[ref_sym], source)
        end

        # Try fuzzy search in database
        resolved = fuzzy_search(model_ref, source: source)
        return resolved if resolved

        # Try preset resolution
        preset_result = PresetResolver.resolve(ref_sym)
        return preset_result.first if preset_result&.any?

        # Return nil if can't resolve
        nil
      end

      # Fuzzy search for model in database
      def fuzzy_search(query, source: :openrouter)
        return nil unless defined?(Model)

        query_str = query.to_s.downcase
          .gsub(/[_-]/, "")  # Remove separators
          .gsub(/\d+\.?\d*/, "") # Remove version numbers for initial search

        # Try exact match first (case insensitive)
        model = Model.where("LOWER(name) = ? OR LOWER(model_id) = ?",
          query.to_s.downcase, query.to_s.downcase).first
        return format_model_string(model, source) if model

        # Try partial match on name
        model = Model.where("LOWER(name) LIKE ?", "%#{query_str}%")
          .order("LENGTH(name) ASC") # Prefer shorter matches
          .first
        return format_model_string(model, source) if model

        # Try matching on provider + name
        if query_str.include?("claude")
          model = Model.by_provider("anthropic")
            .where("LOWER(name) LIKE ?", "%claude%")
            .order(:name)
            .first
        elsif query_str.include?("gpt")
          model = Model.by_provider("openai")
            .where("LOWER(name) LIKE ?", "%gpt%")
            .order(:name)
            .first
        elsif query_str.include?("gemini")
          model = Model.by_provider("google")
            .where("LOWER(name) LIKE ?", "%gemini%")
            .order(:name)
            .first
        elsif query_str.include?("llama")
          model = Model.where("LOWER(provider) LIKE ?", "%meta%")
            .where("LOWER(name) LIKE ?", "%llama%")
            .order(:name)
            .first
        end

        format_model_string(model, source) if model
      end

      # Format model object to proper string for RubyLLM
      def format_model_string(model, source)
        return nil unless model

        case source
        when :openrouter
          # OpenRouter format: provider/model-id
          "#{model.provider}/#{model.model_id}"
        when :bedrock
          # AWS Bedrock uses different format
          "#{model.provider}.#{model.model_id}"
        when :openai
          # OpenAI direct API doesn't need provider prefix
          model.model_id
        else
          "#{model.provider}/#{model.model_id}"
        end
      end

      # Format model string for specific source
      def format_for_source(model_string, source)
        return model_string if source == :openrouter

        # For other sources, might need different formatting
        case source
        when :bedrock
          # AWS Bedrock uses different format
          model_string.gsub("/", ".")
        when :openai
          # OpenAI direct API doesn't need provider prefix
          model_string.split("/").last
        else
          model_string
        end
      end

      # Search models by similarity score
      def search_similar(query, limit: 5)
        return [] unless defined?(Model)

        query_str = query.to_s.downcase

        models = Model.all.map do |model|
          score = similarity_score(query_str, model)
          { model: model, score: score }
        end

        models.select { |m| m[:score] > 0 }
          .sort_by { |m| -m[:score] }
          .take(limit)
          .map { |m| { name: m[:model].display_name, score: m[:score] } }
      end

      private

      # Calculate similarity score between query and model
      def similarity_score(query, model)
        score = 0
        query_parts = query.gsub(/[^a-z0-9]/, " ").split

        # Check name match
        name_lower = model.name.downcase
        query_parts.each do |part|
          score += 10 if name_lower.include?(part)
        end

        # Check provider match
        provider_lower = model.provider.downcase
        query_parts.each do |part|
          score += 5 if provider_lower.include?(part)
        end

        # Check model_id match
        model_id_lower = model.model_id.downcase
        query_parts.each do |part|
          score += 8 if model_id_lower.include?(part)
        end

        score
      end
    end
  end
end
