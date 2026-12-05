# frozen_string_literal: true

module Triptych
  module Radio
    # Writers — the ONLY door into writers_room from triptych-radio (spec v0.3
    # boundary rule 3). Two entry points: persona lookup and talk-shorts. No
    # other triptych file may reference WritersRoom constants.
    #
    # Each channel (lane) gets one station project in writers_room and one DJ
    # persona character inside it (OD-3). The persona carries a PersonalityCard
    # the operator shapes over time — that card, not hardcoded strings, is what
    # gives every channel its voice.
    module Writers
      DEFAULT_DJ_NAME = "The Night Owl"

      module_function

      # lane → WritersRoom::Character (the DJ persona), creating the station
      # project, character, profile, and personality card on first use.
      # Returns nil when writers_room isn't loaded (the radio must still work).
      def persona_for(lane)
        return nil unless defined?(::WritersRoom::Project)

        project = station_project_for(lane)
        character = project.characters.find_or_initialize_by(name: dj_name_for(lane))
        if character.new_record?
          character.description = "DJ persona for the #{lane.name} channel"
          character.save!
        end

        ensure_personality_card(character)
        character
      rescue StandardError => e
        Rails.logger.warn("[Triptych::Radio::Writers] persona_for failed: #{e.message}") if defined?(Rails)
        nil
      end

      def station_project_for(lane)
        ::WritersRoom::Project.find_or_create_by!(name: "Radio Station: #{lane.name}") do |proj|
          proj.description = "Station project for the #{lane.name} channel — DJ persona and talk-shorts live here"
          proj.status = "active"
        end
      end

      def dj_name_for(lane)
        lane.data_hash.dig("settings", "dj_name").presence || DEFAULT_DJ_NAME
      end

      def ensure_personality_card(character)
        return if character.personality_card.present?

        profile = ::WritersRoom::CharacterProfile.find_or_create_by!(character: character)
        card = ::WritersRoom::PersonalityCard.create!(
          template: false,
          name: "#{character.name} voice",
          voice_profile: {
            "tone" => "warm, unhurried, late-night intimate",
            "vocabulary_level" => "conversational, unpretentious",
            "speech_pace" => "slow and deliberate",
            "tts_model" => "heygen/heygen-voice-1-turbo:free", # dev-free tier; production voices per MODEL_GUIDANCE
            "voice_id" => nil # set per-persona once voices are auditioned (B3)
          },
          speech_patterns: ["addresses the listener directly, as if one person is awake out there"],
          personality_traits: { "curiosity" => 7, "wryness" => 6 }
        )
        profile.update!(personality_card: card)
      end

      # — future entry point (B4): talk_short!(channel, premise) → script —
    end
  end
end
