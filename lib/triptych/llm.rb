# frozen_string_literal: true

require "json"
require_relative "../writers_room/llm_kit"

# Compatibility alias for callers written against `include LLMKit::Configurable`.
# Resolution order (LFB-350): the llm_kit gem's own Configurable when bundled;
# otherwise the vendored writers_room concern (now WritersRoom::LLMKit).
unless defined?(LLMKit::Configurable)
  if defined?(LLMKit)
    LLMKit::Configurable = LLMKit
  elsif defined?(WritersRoom::LLMKit)
    WritersRoom::LLMKit::Configurable = WritersRoom::LLMKit
    LLMKit = WritersRoom::LLMKit # legacy callers referencing the bare constant
  end
end

module Triptych
  # Unified LLM resolution, chat completion, structured JSON parsing, and
  # OpenAI/OpenRouter tool-calling wrapper for Triptych services.
  #
  # Wraps `LLMKit` model/preset resolution and `SavvyOpenrouter::Client` (when
  # mounted in VAMP) while supporting an injectable `client:` / `test_client`
  # seam for fast, deterministic offline unit tests.
  module LLM
    DEFAULT_MODEL = "nvidia/nemotron-3.5-super-vl:free"

    # `LLMKit::Configurable` resolves to the llm_kit gem mixin when bundled, or
    # the vendored writers_room concern via the alias above — either way,
    # `base.include` propagates `primary_llm`/`resolve_llm` correctly.
    def self.included(base)
      base.include(::LLMKit::Configurable)
    end

    class << self
      attr_accessor :test_client

      def dev_free_only?
        return false if ENV["ALLOW_PAID_LLM"] == "1"
        return true if defined?(::Rails) && ::Rails.respond_to?(:env) && (::Rails.env.development? || ::Rails.env.test?)

        false
      end

      def available_models
        models = [DEFAULT_MODEL]
        if defined?(::SavvyOpenrouter) && ::SavvyOpenrouter.respond_to?(:configuration)
          cfg = ::SavvyOpenrouter.configuration&.default_model
          models << cfg if cfg.present?
        end
        models.concat([
          "google/gemini-2.0-flash-exp:free",
          "meta-llama/llama-3.3-70b-instruct:free",
          "qwen/qwen-2.5-72b-instruct:free"
        ])
        if File.file?(llmkit_cache_path)
          cache = YAML.safe_load(File.read(llmkit_cache_path)) || {}
          Array(cache["categories"]&.values).each do |cat|
            models << cat["top_free"] if cat.is_a?(Hash) && cat["top_free"].present?
          end
        end
        models.uniq
      rescue StandardError
        [DEFAULT_MODEL]
      end

      def resolve_model(model_or_preset = nil)
        if model_or_preset.is_a?(String) && model_or_preset.include?("/")
          return model_or_preset
        end

        if model_or_preset && !dev_free_only?
          resolved = llmkit_resolve(model_or_preset)
          return resolved if resolved
        end

        if defined?(::SavvyOpenrouter) && ::SavvyOpenrouter.respond_to?(:configuration)
          cfg_model = ::SavvyOpenrouter.configuration&.default_model
          return cfg_model if cfg_model && !cfg_model.empty?
        end

        DEFAULT_MODEL
      end

      # Resolve a preset/alias/model ref through whichever LLMKit is loaded:
      # the llm_kit gem (`LLMKit::Resolver`) or the vendored writers_room copy
      # (`LLMKit::PresetResolver` + `LLMKit::ModelResolver`).
      def llmkit_resolve(ref)
        if defined?(::LLMKit::Resolver)
          llmkit_gem_resolver.resolve_first(Array(ref))
        elsif defined?(::LLMKit::PresetResolver) && defined?(::LLMKit::ModelResolver)
          Array(::LLMKit::PresetResolver.resolve(ref)).each do |preset_ref|
            resolved = ::LLMKit::ModelResolver.resolve(preset_ref)
            return resolved if resolved
          end
          ::LLMKit::ModelResolver.resolve(ref)
        end
      end

      def llmkit_gem_resolver
        @llmkit_gem_resolver ||= ::LLMKit::Resolver.new(
          config_path: llmkit_config_path,
          cache_path: llmkit_cache_path
        )
      end

      def llmkit_config_path
        path = ENV["LLM_KIT_CONFIG_PATH"].presence
        return path if path

        if defined?(::Rails) && ::Rails.respond_to?(:root) && ::Rails.root
          candidate = ::Rails.root.join("config", "openrouter_presets.yml")
          return candidate.to_s if File.file?(candidate)
        end

        File.join(Dir.pwd, "config", "openrouter_presets.yml")
      end

      def llmkit_cache_path
        ENV["LLM_KIT_CACHE_PATH"].presence || File.join(Dir.pwd, ".cache", "openrouter_models.yml")
      end

      def default_client
        return test_client if test_client
        return ::SavvyOpenrouter::Client.new if defined?(::SavvyOpenrouter::Client)

        raise Triptych::Error, "No LLM client configured (SavvyOpenrouter unavailable and Triptych::LLM.test_client not set)"
      end

      def chat(model: nil, preset: nil, client: nil)
        resolved = model ? resolve_model(model) : resolve_model(preset)
        ChatSession.new(client: client || default_client, model: resolved)
      end

      def extract_json(text)
        return {} if text.nil?
        return text if text.is_a?(Hash) || text.is_a?(Array)

        cleaned = text.to_s.strip
        cleaned = cleaned.sub(/\A```(?:json)?\s*/i, "").sub(/\s*```\z/, "").strip
        JSON.parse(cleaned)
      rescue JSON::ParserError
        if (obj_match = cleaned[/\{.*\}/m])
          JSON.parse(obj_match) rescue {}
        elsif (arr_match = cleaned[/\[.*\]/m])
          JSON.parse(arr_match) rescue []
        else
          {}
        end
      end
    end

    class ChatSession
      attr_reader :client, :model, :messages

      def initialize(client:, model:)
        @client = client
        @model = model
        @messages = []
      end

      def with_instructions(system_prompt)
        @messages << { role: "system", content: system_prompt.to_s } if system_prompt && !system_prompt.to_s.empty?
        self
      end

      def ask(user_prompt, system: nil, tools: nil, temperature: nil)
        with_instructions(system) if system
        @messages << { role: "user", content: user_prompt.to_s }
        complete(tools: tools, temperature: temperature)
      end

      def ask_json(user_prompt, system: nil, temperature: 0.3)
        resp = ask(user_prompt, system: system, temperature: temperature)
        Triptych::LLM.extract_json(resp.content)
      end

      def continue(tools: nil, temperature: nil)
        complete(tools: tools, temperature: temperature)
      end

      def push(message)
        @messages << message
        self
      end

      private

      def complete(tools: nil, temperature: nil)
        opts = {}
        opts[:tools] = tools if tools && !tools.empty?
        opts[:temperature] = temperature unless temperature.nil?

        raw = if @client.respond_to?(:chat) && @client.chat.respond_to?(:completions)
          @client.chat.completions(messages: @messages, model: @model, **opts)
        elsif @client.respond_to?(:completions)
          @client.completions(messages: @messages, model: @model, **opts)
        elsif @client.respond_to?(:call)
          @client.call(messages: @messages, model: @model, **opts)
        else
          raise Triptych::Error, "Unsupported LLM client: #{@client.class}"
        end

        Response.new(raw)
      end
    end

    class Response
      attr_reader :raw

      def initialize(raw)
        @raw = raw || {}
      end

      def content
        return @raw.to_s if @raw.is_a?(String)

        message&.dig(:content) || message&.dig("content") || ""
      end

      def json
        Triptych::LLM.extract_json(content)
      end

      def tool_calls
        calls = message&.dig(:tool_calls) || message&.dig("tool_calls") || []
        calls.map do |tc|
          fn = tc.dig(:function) || tc.dig("function") || {}
          {
            id: tc[:id] || tc["id"],
            name: fn[:name] || fn["name"],
            arguments: parse_arguments(fn[:arguments] || fn["arguments"])
          }
        end
      end

      def raw_message
        msg = message || { content: content }
        return msg if msg.dig(:role) || msg.dig("role")

        { role: "assistant" }.merge(msg)
      end

      private

      def message
        return nil unless @raw.is_a?(Hash)

        @raw.dig(:choices, 0, :message) || @raw.dig("choices", 0, "message") || @raw[:message] || @raw["message"]
      end

      def parse_arguments(val)
        return {} if val.nil?
        return val if val.is_a?(Hash)

        JSON.parse(val.to_s)
      rescue JSON::ParserError
        {}
      end
    end
  end
end
