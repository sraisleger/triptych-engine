# frozen_string_literal: true

module Triptych
  module Storyboard
    # Entry job: composes the prompt, launches the Darkroom prediction, then
    # hands off to PlateJob polling. Kept separate so a batch can enqueue many
    # cheap launch jobs without holding workers during provider latency.
    class GeneratePlateJob < ApplicationJob
      queue_as :default

      def perform(frame_id, model_slug: nil, seed: nil, prompt_override: nil, derived_from_plate_id: nil)
        frame = Triptych::Storyboard::Frame.active.find(frame_id)
        plate = PlateGenerator.new(
          frame:,
          model_slug: model_slug.presence || PlateGenerator::DEFAULT_MODEL,
          seed: seed,
          prompt_override: prompt_override,
          derived_from_plate_id: derived_from_plate_id
        ).call
        PlateJob.set(wait: 5.seconds).perform_later(plate.id, poll_count: 0)
        plate
      end
    end
  end
end
