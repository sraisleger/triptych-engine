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

      def initialize(frame:, model_slug: DEFAULT_MODEL, seed: nil, steps: DEFAULT_STEPS)
        @frame = frame
        @scene = frame.scene
        @model_slug = model_slug
        @seed = seed
        @steps = steps
      end

      def call
        item = @scene.board&.lane&.items&.detect { |i| Triptych::Radio::SongKey.for(i) == @scene.song_key }
        timing = TimingSource.for_item(item)
        composed = PromptComposer.new(scene: @scene, frame: @frame, timing:).call

        plate = Plate.new(parent_id: @frame.id)
        plate.name = "generated #{Time.current.strftime('%H:%M:%S')}"
        plate.frmt = "generated"
        plate.status = "pending"
        plate.prompt = composed.prompt
        plate.negative_prompt = composed.negative_prompt
        plate.model = @model_slug
        plate.seed = @seed
        plate.aspect = @scene.board&.aspect || "9:16"
        plate.lyric_influence = composed.lyric_influence
        plate.lyric_lines_used = composed.lyric_lines_used
        plate.generation_meta = { "steps" => @steps, "parts" => composed.parts }
        plate.save!

        input = {
          prompt: composed.prompt,
          negative_prompt: composed.negative_prompt,
          aspect_ratio: plate.aspect,
          num_inference_steps: @steps,
          output_format: "webp",
          num_outputs: 1
        }
        input[:seed] = @seed if @seed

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
    end
  end
end
