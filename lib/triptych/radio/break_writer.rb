# frozen_string_literal: true

module Triptych
  module Radio
    # BreakWriter — generates scripted radio breaks (spec v0.3 §B2). Uses
    # Triptych::LLM + Triptych::Prompts (boundary rule 2) and reaches the DJ
    # persona only through Triptych::Radio::Writers (boundary rule 3).
    # Output is ALWAYS a draft — nothing airs until approved (rule 6).
    class BreakWriter
      PACK_PATH = File.expand_path("../../../config/prompt_controls/radio_breaks.yml", __dir__)

      TEMPLATE = <<~TPL
        You are {{dj_name}}, the DJ of "{{channel_name}}" on Triptych Wireless.
        Write a script for one radio break of type: {{kind_label}}.

        {{persona_block}}

        CONTEXT
        - Channel: {{channel_name}}
        - Arc phase of the current stretch of playlist: {{arc_phase}}
        - Song this break attaches to: "{{song_title}}" (key: {{song_key}})
        - Placement: {{placement}}
        - Song facts: {{song_facts}}
        {{lyrics_block}}
        {{recent_breaks_block}}

        Write ONLY the words the DJ will speak — no stage directions, no
        sound-effect notation, no timestamps, no quotation marks. A few short
        sentences. Plain spoken language. End cleanly.
      TPL

      def initialize(lane:, kind:, item: nil, preset: :night_owl_standard, client: nil)
        @lane = lane
        @kind = kind
        @item = item
        @preset = preset
        @client = client
      end

      # Generate → persist a draft Break with full provenance. Returns the obj.
      def write!
        persona = Writers.persona_for(@lane)
        user_prompt = builder(persona).build
        model = Triptych::LLM.chat(client: @client).model
        script = Triptych::LLM.chat(client: @client).ask(user_prompt, system: system_prompt).content.strip
        raise Triptych::Error, "the model returned an empty script" if script.blank?

        Break.create!(
          name: "#{@kind.tr('_', ' ')} — #{song_title}",
          frmt: @kind,
          parent_id: @lane.id,
          status: "draft",
          content: script,
          data: {
            "song_key" => song_key,
            "placement" => placement,
            "source" => "generated",
            "persona_id" => persona&.id,
            "model" => model,
            "prompt_preset" => @preset.to_s,
            "generated_at" => Time.current.iso8601
          }
        )
      end

      def builder(persona)
        Triptych::Prompts::PromptBuilder.new
          .prompt(TEMPLATE)
          .slots(slot_values(persona))
          .with_controls(preset_controls)
      end

      def preset_controls
        yaml = YAML.safe_load(File.read(PACK_PATH))
        (yaml["presets"] || {})[@preset.to_s] || {}
      end

      private

      def system_prompt
        "You are a radio DJ writing your own on-air copy. Output only the spoken words."
      end

      def slot_values(persona)
        {
          "dj_name" => persona&.name || Writers::DEFAULT_DJ_NAME,
          "channel_name" => @lane.name,
          "kind_label" => @kind.tr("_", " "),
          "persona_block" => persona_block(persona),
          "arc_phase" => arc_phase,
          "song_title" => song_title,
          "song_key" => song_key || "(none)",
          "placement" => placement,
          "song_facts" => song_facts,
          "lyrics_block" => lyrics_block,
          "recent_breaks_block" => recent_breaks_block
        }
      end

      def persona_block(persona)
        card = persona&.personality_card
        return "" unless card

        "YOUR VOICE (stay in character):\n#{card.to_prompt}"
      end

      def arc_phase
        idx = @lane.items.index { |i| i.id == @item&.id } || 0
        ChannelArc.phase_for(idx, @lane.items.size)
      end

      def song_title
        return "the music" unless @item

        key = SongKey.for(@item)
        key.present? ? @item.effective_snapshot["title"].to_s.sub(Triptych::Radio::SongKey::VARIANT_SUFFIX, "").strip.presence || "the music" : "the music"
      end

      def song_key
        @item && SongKey.for(@item)
      end

      def placement
        return "floating" unless @item

        "before"
      end

      def song_facts
        return "none available" unless @item&.effective_snapshot

        snap = @item.effective_snapshot
        parts = []
        parts << "moods: #{Array(snap['moods']).join(', ')}" if snap["moods"].present?
        parts << "genres: #{Array(snap['genres']).join(', ')}" if snap["genres"].present?
        parts << "energy: #{snap['energy']}" if snap["energy"].present?
        parts << "key: #{snap['key']} #{snap['scale']}" if snap["key"].present?
        parts << "bpm: #{snap['bpm']}" if snap["bpm"].present?
        parts.presence&.join("; ") || "analyzed catalog track"
      end

      def lyrics_block
        return "" unless @item

        path = SongKey.lyrics_path(song_key)
        return "" unless path

        excerpt = File.read(path)

        "LYRICS EXCERPT (for flavor — do not quote more than a few words):\n#{excerpt[0, 600]}"
      end

      # Repeat avoidance (LFB-506): the last few breaks for this song so the
      # model doesn't rerun the same material.
      def recent_breaks_block
        return "" if song_key.blank?

        recent = Break.active.for_song(song_key).order(id: :desc).limit(5).filter_map(&:content)
        return "" if recent.empty?

        lines = recent.map { |c| "- #{c[0, 160]}" }.join("\n")
        "ALREADY SAID (do not repeat this material):\n#{lines}"
      end
    end
  end
end
