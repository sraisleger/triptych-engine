# frozen_string_literal: true

module Triptych
  module Storyboard
    # Launches one plate generation through Darkroom `text_to_image`.
    # Generation is asynchronous: this stores the Darkroom prediction id on
    # the Plate immediately and leaves finalization to PlateJob polling.
    class PlateGenerator
      TOOL_SLUG = "text_to_image"
      DEFAULT_MODEL = "black-forest-labs/flux-schnell"
      DEFAULT_STEPS = 4 # flux-schnell hard cap (Replicate 422); operator decision SD-12 revised

      AVAILABLE_MODELS = [
        ["black-forest-labs/flux-schnell", "FLUX Schnell (fast · default)"],
        ["black-forest-labs/flux-dev", "FLUX Dev (high detail · 24 steps)"],
        ["black-forest-labs/flux.2-klein-4b", "FLUX.2 Klein 4B"],
        ["stability-ai/sdxl", "SDXL"],
        ["bytedance/seedream-4.5", "Seedream 4.5"],
        ["bytedance/seedream-5-lite", "Seedream 5 Lite"],
        ["prunaai/z-image-turbo", "Z-Image Turbo"],
        ["x-ai/grok-imagine-image-2.0", "Grok Imagine 2.0"],
        ["google/gemini-2.5-flash-image", "Nano Banana (Gemini 2.5 Flash)"],
        ["google/gemini-3-pro-image", "Nano Banana Pro (Gemini 3 Pro)"],
        ["openai/gpt-image-1", "GPT Image 1"],
        ["recraft/recraft-v4", "Recraft V4"]
      ].freeze

      MODEL_STEPS = {
        "black-forest-labs/flux-schnell" => 4,
        "black-forest-labs/flux-dev" => 24,
        "stability-ai/sdxl" => 25
      }.freeze

      def initialize(frame:, model_slug: DEFAULT_MODEL, seed: nil, steps: nil, prompt_override: nil, derived_from_plate_id: nil)
        @frame = frame
        @scene = frame.scene
        @model_slug = model_slug.presence || DEFAULT_MODEL
        @seed = seed
        @steps = steps || MODEL_STEPS[@model_slug]
        @prompt_override = prompt_override.presence
        @derived_from_plate_id = derived_from_plate_id.presence
      end

      def call
        item = @scene.board&.lane&.items&.detect { |i| Triptych::Radio::SongKey.for(i) == @scene.song_key }
        timing = TimingSource.for_item(item)
        composed = PromptComposer.new(scene: @scene, frame: @frame, timing:).call
        final_prompt = @prompt_override || composed.prompt

        plate = Plate.new(parent_id: @frame.id)
        plate.name = @derived_from_plate_id ? "edited #{Time.current.strftime('%H:%M:%S')}" : "generated #{Time.current.strftime('%H:%M:%S')}"
        plate.frmt = "generated"
        plate.status = "pending"
        plate.prompt = final_prompt
        plate.negative_prompt = composed.negative_prompt
        plate.model = @model_slug
        plate.seed = @seed
        plate.aspect = @scene.board&.aspect || "9:16"
        plate.lyric_influence = composed.lyric_influence
        plate.lyric_lines_used = composed.lyric_lines_used
        plate.derived_from_plate_id = @derived_from_plate_id if @derived_from_plate_id
        plate.generation_meta = { "steps" => @steps, "parts" => composed.parts, "prompt_override" => @prompt_override.present? }
        plate.save!

        input = {
          prompt: final_prompt,
          negative_prompt: composed.negative_prompt,
          aspect_ratio: plate.aspect,
          output_format: "webp",
          num_outputs: 1
        }
        input[:num_inference_steps] = @steps if @steps
        input[:seed] = @seed if @seed
        input = sanitize_input(input)

        response = Triptych::Adapters::MediaGen.execute_tool(
          tool_slug: TOOL_SLUG, input:, model_slug: @model_slug,
          caller_ref: { plate_id: plate.id, frame_id: @frame.id, scene_id: @scene.id }
        )
        prediction = response.is_a?(Hash) ? response[:result] : response
        plate.prediction_id = prediction.respond_to?(:id) ? prediction.id : prediction.to_s
        plate.save!
        plate
      rescue => e
        plate&.update(status: "failed", generation_meta: plate.generation_meta.merge("error" => e.message)) if plate&.persisted?
        raise
      end

      private

      # Adapt the universal generation payload to the target model's actual
      # input schema. Replicate models validate strictly (422 on unknown
      # keys/enums); OpenRouter models map scalar params to chat-completion
      # params, so only the multimodal core payload is safe to forward.
      def sanitize_input(input)
        model = darkroom_model
        return input.slice(:prompt, :negative_prompt, :aspect_ratio, :size) if model&.respond_to?(:openrouter?) && model.openrouter?

        schema_props = replicate_input_properties
        return fallback_compat(input) if schema_props.empty?

        sanitized = input.select { |k, _| schema_props.key?(k.to_s) || k == :prompt }
        if schema_props.key?("output_format")
          allowed = schema_props.dig("output_format", "enum") || schema_props.dig("output_format", "allOf", 0, "enum") || []
          sanitized[:output_format] = allowed.include?("webp") ? "webp" : "png"
        end
        unless schema_props.key?("aspect_ratio")
          sanitized.delete(:aspect_ratio)
          sanitized[:size] = "9:16" if schema_props.key?("size")
        end
        sanitized
      rescue StandardError
        fallback_compat(input)
      end

      def replicate_input_properties
        @replicate_schema_props ||= begin
          owner, name = @model_slug.split("/", 2)
          schema = ::Darkroom::Client.instance.fetch_input_schema(owner: owner, name: name)
          schema.dig("components", "schemas", "Input", "properties") || {}
        rescue StandardError
          {}
        end
      end

      def darkroom_model
        return nil unless defined?(::Darkroom::Model)
        ::Darkroom::Model.find_by(slug: @model_slug)
      rescue StandardError
        nil
      end

      # Curated offline/test fallback when no schema can be fetched.
      def fallback_compat(input)
        or_model = @model_slug.match?(/gemini|gpt-image|recraft|flux\.2-klein|qwen-image/) ||
                   (darkroom_model&.respond_to?(:openrouter?) && darkroom_model.openrouter?)
        if or_model
          input.slice(:prompt, :negative_prompt, :aspect_ratio, :size)
        elsif @model_slug.include?("seedream")
          input.except(:output_format, :num_inference_steps, :negative_prompt)
        elsif @model_slug.include?("sdxl")
          input.merge(output_format: "png")
        else
          input
        end
      end
    end
  end
end
