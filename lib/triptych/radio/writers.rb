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
        character.reload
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

      def ensure_personality_card(character, voice_profile: {}, speech_patterns: nil, personality_traits: nil)
        existing_profile = ::WritersRoom::CharacterProfile.find_by(character: character)
        return if existing_profile&.personality_card.present?

        profile = existing_profile || ::WritersRoom::CharacterProfile.create!(character: character)
        card = ::WritersRoom::PersonalityCard.create!(
          template: false,
          name: "#{character.name} voice",
          voice_profile: {
            "tone" => "warm, unhurried, late-night intimate",
            "vocabulary_level" => "conversational, unpretentious",
            "speech_pace" => "slow and deliberate",
            "tts_model" => "fish-audio/s3-pro:free", # verified dev-free MP3 tier; production voices per MODEL_GUIDANCE
            "voice_id" => nil # Fish uses its provider default until voices are auditioned (B3)
          }.merge(voice_profile.stringify_keys),
          speech_patterns: speech_patterns.presence || ["addresses the listener directly, as if one person is awake out there"],
          personality_traits: personality_traits.presence || { "curiosity" => 7, "wryness" => 6 }
        )
        profile.update!(personality_card: card)
      end

      # Resolve the voicing metadata for a break without letting radio code
      # reach into writers_room directly. Explicit persona ids win (generated
      # breaks), then lane personas, then an empty profile → adapter defaults.
      def voice_profile_for(persona_id: nil, lane: nil)
        return {} unless defined?(::WritersRoom::Character)

        character = ::WritersRoom::Character.find_by(id: persona_id) if persona_id.present?
        character ||= persona_for(lane) if lane
        character&.personality_card&.voice_profile || {}
      rescue StandardError => e
        Rails.logger.warn("[Triptych::Radio::Writers] voice_profile_for failed: #{e.message}") if defined?(Rails)
        {}
      end

      def talk_short!(channel, premise = nil, item: nil, placement: "before", client: nil, director_model: nil)
        TalkShort.new(
          lane: channel,
          premise: premise,
          item: item,
          placement: placement,
          client: client,
          director_model: director_model
        ).call
      end
    end
  end
end
