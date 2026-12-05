# frozen_string_literal: true

module Triptych
  module Adapters
    # Seam to OpenRouter's `/audio/speech` endpoint. Dev routing stays on the
    # verified zero-cost Fish Audio tier; production providers can sit behind
    # this same facade later (OD-2 amendment, MODEL_GUIDANCE §2).
    module Voice
      DEFAULT_MODEL = "fish-audio/s3-pro:free"
      DEFAULT_FORMAT = "mp3"

      # OpenRouter publishes no voice catalog for the free Fish variants; their
      # provider default is intentional. HeyGen does require a voice, so keep a
      # conservative dev default for personas that have not been auditioned yet.
      MODEL_DEFAULT_VOICES = {
        "heygen/heygen-voice-1-turbo:free" => "bram",
        "heygen/heygen-voice-1-turbo" => "bram",
        "heygen/heygen-voice-1" => "bram"
      }.freeze

      class << self
        attr_accessor :test_client

        def available?
          !test_client.nil? || defined?(::SavvyOpenrouter::Client)
        end

        def speech(input:, model: DEFAULT_MODEL, voice: nil, response_format: DEFAULT_FORMAT, speed: nil, client: nil)
          raise Triptych::Error, "voice input is blank" if input.to_s.strip.empty?

          resolved_model = model.presence || DEFAULT_MODEL
          params = {
            model: resolved_model,
            input: input.to_s,
            response_format: response_format.presence || DEFAULT_FORMAT
          }
          resolved_voice = voice.presence || default_voice_for(resolved_model)
          params[:voice] = resolved_voice if resolved_voice.present?
          params[:speed] = speed if speed.present?

          audio_client = client || default_client
          audio_client.audio.speech(**params)
        end

        def default_voice_for(model)
          MODEL_DEFAULT_VOICES[model.to_s]
        end

        def default_client
          return test_client if test_client
          return ::SavvyOpenrouter::Client.new if defined?(::SavvyOpenrouter::Client)

          raise Triptych::Error, "No voice client configured (SavvyOpenrouter unavailable and Triptych::Adapters::Voice.test_client not set)"
        end
      end
    end
  end
end
