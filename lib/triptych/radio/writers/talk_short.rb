# frozen_string_literal: true

require "yaml"

module Triptych
  module Radio
    module Writers
      class TalkShort
        HEYGEN_MODEL = "heygen/heygen-voice-1-turbo:free"
        DEFAULT_DIRECTOR_MODEL = "nvidia/nemotron-3-ultra-550b-a55b:free"
        VOICE_IDS = %w[bram gareth nadine tabitha].freeze
        MAX_TURNS = 6
        PACK_PATH = File.expand_path("../../../../config/prompt_controls/radio_breaks.yml", __dir__)

        SCENE_SETUP_TEMPLATE = <<~TPL
          {{premise_text}}
          Station context: {{station_context}}
          This is a short live radio segment between the station DJ and one caller or guest.
          Keep it under ninety seconds when read aloud. Stay conversational, concrete, and emotionally truthful.
          Do not narrate actions, read stage directions, mention being an AI, or use quotation marks.
          End the segment cleanly so the music can return.
        TPL

        GUESTS = {
          "yogi" => {
            name: "Yogi Watson",
            archetype: "guardian",
            voice_style: "warm, amused, unhurried astral philosopher",
            description: "Guided astral meditation host with an Alan Watts cadence and genuine reverence for liminal states.",
            stations: %w[kmtm wvdo network]
          },
          "gonzalez" => {
            name: "Dr. Juan Gonzalez",
            archetype: "reason",
            voice_style: "deadpan velvet-voiced late-night paranormal call-in host",
            description: "Coast-to-coast style host fielding impossible reports as if they were ordinary traffic weather.",
            stations: %w[wvdo krot network]
          },
          "thomas" => {
            name: "Thomas Hunter",
            archetype: "contagonist",
            voice_style: "caffeinated gonzo man-on-the-street conspiracist",
            description: "Unhinged field caller phoning in from near a suspected GroundUP server farm.",
            stations: %w[krot network]
          },
          "tamsin" => {
            name: "Tamsin Holloway",
            archetype: "sidekick",
            voice_style: "hyper-earnest public-radio arts interstitial host",
            description: "Local Focus host who continues profound interviews that never existed.",
            stations: %w[kmtm wvdo krot network]
          },
          "mabel" => {
            name: "Mabel Vance",
            archetype: "emotion",
            voice_style: "chain-smoking gravel-voiced torch-folk singer",
            description: "Porch-bound KMTM singer whose every lyric is a letter to a ghost she forgot to mail.",
            stations: %w[kmtm]
          },
          "delphine" => {
            name: "Delphine LaRue",
            archetype: "emotion",
            voice_style: "velvet noir chanteuse",
            description: "WVDO singer who performs at 2:30 AM in half-empty French Quarter lounges.",
            stations: %w[wvdo]
          },
          "static" => {
            name: "Static Mercy",
            archetype: "skeptic",
            voice_style: "paranoid tape-loop obsessive",
            description: "KROT tape-loop artist speaking from a broken reel-to-reel bunker session.",
            stations: %w[krot]
          }
        }.freeze

        def initialize(lane:, premise: nil, item: nil, placement: "before", client: nil, director_model: nil)
          @lane = lane
          @explicit_premise = premise
          @item = item
          @placement = placement
          @client = client
          @director_model = director_model || DEFAULT_DIRECTOR_MODEL
        end

        def call
          premise = Premise.for(lane: lane, item: item, premise: explicit_premise)
          project = Writers.station_project_for(lane)
          project.enable_subtext! unless project.subtext_enabled?

          dj = Writers.persona_for(lane)
          raise Triptych::Error, "station DJ persona unavailable" unless dj

          prepare_character(dj, role: :dj)
          guest = guest_for(project)
          scene = create_scene(project, dj, guest, premise)
          subtext_engine = build_subtext_engine(project)
          director = SceneDirector.new(
            scene,
            client: client,
            director_model: director_model,
            subtext_engine: subtext_engine
          )

          unless director.execute
            raise Triptych::Error, "talk-short scene failed: #{director.errors.join(', ')}"
          end

          scene.reload
          exported = ::WritersRoom::TranscriptExporter.new(scene, format: :plain).export
          script = extract_dialog(exported, scene.characters.map(&:name))
          raise Triptych::Error, "talk-short scene produced no usable dialog" if script.blank?
          raise Triptych::Error, "talk-short scene contains unresolved fallback dialog" if script.match?(/\[.+? has no response\]/)
          raise Triptych::Error, "talk-short scene did not use both participants" if script_lines(script).map { |line| line[:speaker] }.uniq.size < 2

          create_break(scene, dj, guest, premise, script)
        end

        private

        attr_reader :lane, :explicit_premise, :item, :placement, :client, :director_model

        def prepare_character(character, role:, guest_config: nil)
          character.description = guest_config[:description] if guest_config && character.description.blank?
          character.archetype = guest_config[:archetype] if guest_config && character.archetype.blank?
          character.voice_style = guest_config[:voice_style] if guest_config && character.voice_style.blank?
          character.system_prompt = default_system_prompt(character, role: role) if character.system_prompt.blank?
          config = character.llm_config.to_h
          character.llm_config = config.merge("model" => director_model) if config["model"].blank?
          character.save! if character.changed?

          if guest_config
            Writers.ensure_personality_card(
              character,
              voice_profile: { "tts_model" => Triptych::Adapters::Voice::DEFAULT_MODEL, "voice_id" => nil },
              speech_patterns: [guest_config[:voice_style]],
              personality_traits: { "eccentricity" => 7, "broadcast_presence" => 8 }
            )
          else
            Writers.ensure_personality_card(character)
          end
          character.reload
        end

        def default_system_prompt(character, role:)
          context = station_context(lane)
          if role == :dj
            "You are #{character.name}, the station DJ for #{lane.name}. #{context} Speak like a real late-night radio host: intimate, concise, humane, and grounded in the music. Keep every response to one or two sentences."
          else
            "You are #{character.name}, calling into #{lane.name}. #{character.description} The station context is: #{context} Stay concise, strange, and emotionally truthful. Keep every response to one or two sentences."
          end
        end

        def station_context(lane)
          case station_key_for(lane)
          when "kmtm"
            "KMTM is a dusty western-purgatory signal: frontier fatalism, heat mirage, emotional check-ins awkwardly imposed by corporate wellness culture."
          when "wvdo"
            "WVDO is a humid New Orleans torch-funk signal: tarot, fatalistic romance, botanica shadow, and corporate euphemisms for curses."
          when "krot"
            "KROT is a paranoid Mount Shasta bunker signal: trip-hop decay, conspiracy, static, open-source dread, and a forced corporate rebrand no one respects."
          else
            "The network broadcast is liminal late-night radio caught between corporate compliance and the underworld."
          end
        end

        def guest_for(project)
          roster = guest_roster_for(lane)
          config = roster[guest_rotation_index % roster.size]
          character = project.characters.find_or_initialize_by(name: config[:name])
          prepare_character(character, role: :guest, guest_config: config)
        end

        def guest_rotation_index
          Triptych::Radio::Break.of_kind(:talk_short).channel_scoped(lane.id).count
        end

        def guest_roster_for(lane)
          station = station_key_for(lane)
          roster = GUESTS.values.select { |config| config[:stations].include?(station) }
          roster.presence || GUESTS.values.select { |config| config[:stations].include?("network") }
        end

        def station_key_for(lane)
          name = lane.name.to_s.downcase
          return "kmtm" if name.match?(/meantime|kmtm|deadwood/)
          return "wvdo" if name.match?(/blind love|voodoo|wvdo|new orleans/)
          return "krot" if name.match?(/entropy|atrophy|krot|carrot|shasta/)

          "network"
        end

        def create_scene(project, dj, guest, premise)
          project.scenes.create!(
            name: "Talk Short — #{song_title(premise)} — #{Time.current.strftime('%Y%m%d %H:%M:%S')}",
            description: "Radio talk-short for #{lane.name}",
            setup: scene_setup(premise),
            location: location_for(lane),
            character_ids: [dj.id, guest.id],
            generated: true,
            settings: {
              "current_phase" => premise[:arc_phase],
              "max_turns" => MAX_TURNS,
              "radio_premise" => premise[:text],
              "radio_premise_source" => premise[:source]
            }
          )
        end

        def scene_setup(premise)
          Triptych::Prompts::PromptBuilder.new
            .prompt(SCENE_SETUP_TEMPLATE)
            .slots("premise_text" => premise[:text], "station_context" => station_context(lane))
            .with_controls(talk_short_controls)
            .build
        end

        def talk_short_controls
          yaml = YAML.safe_load(File.read(PACK_PATH))
          (yaml["presets"] || {})["talk_short_scene"] || {}
        rescue StandardError
          {}
        end

        def location_for(lane)
          case station_key_for(lane)
          when "kmtm" then "a rusted repeater tower at the edge of Deadwood"
          when "wvdo" then "the back room of a bayou botanica and gumbo shack"
          when "krot" then "an underground bunker carved into Mount Shasta"
          else "the Triptych Wireless studio"
          end
        end

        def build_subtext_engine(project)
          return nil unless defined?(::WritersRoom::SubtextBehaviorEngine)

          ::WritersRoom::SubtextBehaviorEngine.new(project)
        rescue StandardError => e
          Rails.logger.warn("[Triptych::Radio::Writers] subtext unavailable: #{e.message}") if defined?(Rails)
          nil
        end

        def extract_dialog(exported, speaker_names)
          speakers = speaker_names.map { |name| Regexp.escape(name.to_s) }
          return "" if speakers.empty?

          pattern = speakers.join("|")
          exported.scan(/^(#{pattern}):\s*(.+?)(?=^(?:#{pattern}):|\z)/m).filter_map do |speaker, text|
            normalized = text.to_s.gsub(/\s+/, " ").strip
            "#{speaker}: #{normalized}" if normalized.present?
          end.join("\n")
        end

        def create_break(scene, dj, guest, premise, script)
          lines = script_lines(script)
          cast = voice_cast(lines, [dj, guest])
          Triptych::Radio::Break.create!(
            name: "talk short — #{song_title(premise)}",
            frmt: "talk_short",
            status: "draft",
            parent_id: lane.id,
            content: script,
            data: {
              "song_key" => premise[:song_key],
              "placement" => placement,
              "source" => "generated",
              "persona_id" => dj.id,
              "wr_scene_id" => scene.id,
              "wr_project_id" => scene.project_id,
              "model" => director_model,
              "prompt_preset" => "talk_short_scene",
              "premise" => premise[:text],
              "premise_source" => premise[:source],
              "tarot_card" => premise[:card_name],
              "song_lore" => premise[:lore],
              "arc_phase" => premise[:arc_phase],
              "scene_cost" => scene.cost.to_f,
              "scene_llm_calls" => scene.llm_calls.to_i,
              "scene_status" => scene.status,
              "participants" => [dj, guest].map { |character| { "id" => character.id, "name" => character.name } },
              "voice_cast" => cast,
              "voice_segments" => voice_segments(lines, cast),
              "generated_at" => Time.current.iso8601
            }.compact
          )
        end

        def script_lines(script)
          script.to_s.lines.filter_map do |line|
            match = line.strip.match(/\A([^:]+):\s*(.+)\z/)
            next unless match

            { speaker: match[1].strip, text: match[2].strip }
          end
        end

        def voice_cast(lines, characters)
          speakers = lines.map { |line| line[:speaker] }.uniq
          speakers.each_with_index.map do |speaker, idx|
            character = characters.find { |candidate| candidate.name == speaker }
            {
              "speaker" => speaker,
              "character_id" => character&.id,
              "voice_model" => HEYGEN_MODEL,
              "voice_id" => VOICE_IDS[idx % VOICE_IDS.size]
            }
          end
        end

        def voice_segments(lines, cast)
          by_speaker = cast.index_by { |entry| entry["speaker"] }
          lines.each_with_index.map do |line, idx|
            entry = by_speaker[line[:speaker]] || {}
            {
              "position" => idx,
              "speaker" => line[:speaker],
              "text" => line[:text],
              "character_id" => entry["character_id"],
              "voice_model" => entry["voice_model"],
              "voice_id" => entry["voice_id"]
            }
          end
        end

        def song_title(premise)
          item = premise[:item]
          title = item&.snapshot.to_h["title"].presence || item&.name
          title.to_s.sub(Triptych::Radio::SongKey::VARIANT_SUFFIX, "").strip.presence || lane.name
        end
      end
    end
  end
end
