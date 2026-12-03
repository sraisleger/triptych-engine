# frozen_string_literal: true

module Triptych
  module Prompts
    CONTROLS_DIR = File.expand_path("../../config/prompt_controls", __dir__)
    LEGACY_WR_CONTROLS = File.expand_path("../../config/writers_room.controls.yml", __dir__)

    DOMAINS = %w[lyrics music_gen visual_art narrative daw_producer].freeze

    class << self
      def registry
        @registry ||= build_default_registry
      end

      def reload_registry!
        @registry = build_default_registry
      end

      def builder(custom_registry = registry)
        PromptBuilder.new(custom_registry)
      end

      def build_default_registry
        reg = ControlRegistry.new
        reg.load_from_file(LEGACY_WR_CONTROLS, default_domain: "narrative") if File.exist?(LEGACY_WR_CONTROLS)
        if Dir.exist?(CONTROLS_DIR)
          Dir.glob(File.join(CONTROLS_DIR, "*.yml")).sort.each do |path|
            reg.load_from_file(path)
          end
        end
        reg
      end

      # Seeds default Obj-backed Templates and Presets into VAMP's `objs` table
      # (idempotent: safe to call repeatedly).
      def seed_defaults!
        SchemaBridge.ensure_models!
        return unless ::Obj.connection.data_source_exists?("objs")

        DEFAULT_TEMPLATES.each do |defn|
          rec = Template.active.find_or_initialize_by(name: defn[:name])
          rec.domain = defn[:domain]
          rec.description = defn[:description]
          rec.content = defn[:body]
          rec.active_controls = defn[:active_controls]
          rec.slots = defn[:slots]
          rec.target_tool = defn[:target_tool]
          rec.status ||= "active"
          rec.save!
        end

        DEFAULT_PRESETS.each do |defn|
          rec = Preset.active.find_or_initialize_by(name: defn[:name])
          rec.domain = defn[:domain]
          rec.description = defn[:description]
          rec.control_values = defn[:control_values]
          rec.slot_values = defn[:slot_values] || {}
          rec.tags = defn[:tags] || []
          rec.status ||= "active"
          rec.save!
        end
      end
    end

    DEFAULT_TEMPLATES = [
      {
        name: "lyric-section-composer",
        domain: "lyrics",
        description: "Section-structured lyric drafting grounded in song theme, BPM, and vocal stance",
        body: "Write song lyrics for '{{title}}' in {{key_and_tempo}}.\nCore theme: {{theme}}.\nTarget structure: {{sections}}.",
        slots: %w[title key_and_tempo theme sections],
        active_controls: { "MetaphorDensity" => 6, "MeterStrictness" => 7, "RhymeObliqueness" => 4, "Perspective" => "first_person_intimate" },
        target_tool: "lyrics:draft"
      },
      {
        name: "music-generator-palette",
        domain: "music_gen",
        description: "Reference-conditioned generative music prompt (ACE-Step / MiniMax music-01 / Suno)",
        body: "{{genre_identity}} at {{bpm}} BPM in {{time_signature}}. Vocal delivery: {{vocal_style}}.",
        slots: %w[genre_identity bpm time_signature vocal_style],
        active_controls: { "ArrangementDensity" => 5, "RhythmicPocket" => 0.1, "HarmonicTension" => 5, "BassRole" => "syncopated_pocket", "DynamicArc" => "terraced_chorus_lift" },
        target_tool: "darkroom:music_generator"
      },
      {
        name: "tarot-deck-style-frame",
        domain: "visual_art",
        description: "Composable card illustration prompt (subject + frame + suit style)",
        body: "{{subject}} {{frame}} {{suit_style}}",
        slots: %w[subject frame suit_style],
        active_controls: { "LineworkWeight" => 6, "PaletteTemperature" => -0.3, "SymbolismLiteralness" => 5 },
        target_tool: "darkroom:text_to_image"
      },
      {
        name: "daw-copilot-stance",
        domain: "daw_producer",
        description: "REAPER side-by-side co-producer behavioral stance",
        body: "Assist on REAPER session '{{project_name}}' ({{bpm}} BPM). Focus: {{session_goal}}.",
        slots: %w[project_name bpm session_goal],
        active_controls: { "ProducerAutonomy" => 6, "MixCharacter" => 0.2, "Humanization" => 5 },
        target_tool: "production:copilot"
      }
    ].freeze

    DEFAULT_PRESETS = [
      {
        name: "Nocturne Intimate Lyricist",
        domain: "lyrics",
        description: "Close-mic first-person imagery, slant rhymes, restrained meter",
        control_values: { "MetaphorDensity" => 7, "MeterStrictness" => 8, "RhymeObliqueness" => 6, "Perspective" => "first_person_intimate", "Vernacular" => 0.1, "EmotionalTemperature" => -0.2 },
        tags: %w[lyrics nocturnal slant]
      },
      {
        name: "Direct Anthemic Hook",
        domain: "lyrics",
        description: "Immediate conversational phrasing, tight bar-locked meter, strong end-rhymes",
        control_values: { "MetaphorDensity" => 3, "MeterStrictness" => 9, "RhymeObliqueness" => 2, "Perspective" => "second_person_direct", "Vernacular" => -0.4, "EmotionalTemperature" => 0.7 },
        tags: %w[lyrics chorus hook]
      },
      {
        name: "Motorik Post-Punk Drive",
        domain: "music_gen",
        description: "Pushed 8th-note pocket, angular guitar/synth tone, driving bass anchor",
        control_values: { "ArrangementDensity" => 6, "RhythmicPocket" => 0.5, "HarmonicTension" => 6, "BassRole" => "root_anchor", "GuitarAndSynthTone" => "angular_post_punk", "DynamicArc" => "slow_burn_crescendo" },
        tags: %w[music driving post_punk]
      },
      {
        name: "Warm Tape Soul Pocket",
        domain: "music_gen",
        description: "Laid-back pocket, melodic bass counterpoint, saturated analog warmth",
        control_values: { "ArrangementDensity" => 5, "RhythmicPocket" => -0.4, "HarmonicTension" => 4, "BassRole" => "melodic_counterpoint", "GuitarAndSynthTone" => "warm_tape_saturation", "DynamicArc" => "terraced_chorus_lift" },
        tags: %w[music warm soul]
      }
    ].freeze
  end
end
