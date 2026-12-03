# frozen_string_literal: true

module Triptych
  module Production
    # High-level Production tools exposed to the Co-Pilot agent alongside
    # Scythe's `dsl_production` profile tools.
    module Tools
      DEFINITIONS = [
        {
          name: "preset_capture_from_track",
          description: "Capture an ear-tuned FX chain, single FX, or track template from a live REAPER track into Triptych::Production::StudioPreset.",
          parameters: {
            type: "object",
            properties: {
              track_ref: { type: "string", description: "Track name or 0-based track index in REAPER." },
              name: { type: "string", description: "Preset display name (e.g. 'Night Vocal Chain')." },
              kind: { type: "string", enum: %w[fx_chain single_fx track_template], description: "Capture mode (default fx_chain)." },
              target_role: { type: "string", description: "Mix role (vocals, backing_vocals, drums, bass, guitar, keys, master, send_fx)." },
              notes: { type: "string", description: "Optional engineer notes." }
            },
            required: %w[track_ref name]
          }
        },
        {
          name: "preset_list",
          description: "List saved ear-tuned StudioPresets in Triptych, optionally filtered by target_role.",
          parameters: {
            type: "object",
            properties: {
              role: { type: "string", description: "Optional target_role filter." }
            }
          }
        },
        {
          name: "preset_inspect",
          description: "Inspect a StudioPreset's plugins and normalized parameter values.",
          parameters: {
            type: "object",
            properties: {
              preset_ref: { type: "string", description: "Preset slug, name, or id." }
            },
            required: %w[preset_ref]
          }
        },
        {
          name: "preset_apply_to_track",
          description: "Apply a saved StudioPreset onto a REAPER track, optionally overriding specific parameters (e.g. {\"Wet\" => 0.4}).",
          parameters: {
            type: "object",
            properties: {
              preset_ref: { type: "string", description: "Preset slug, name, or id." },
              track_ref: { type: "string", description: "Target track name or 0-based index." },
              mode: { type: "string", enum: %w[replace append], description: "replace (default, uses <FXCHAIN> chunk) or append." },
              param_overrides: { type: "object", description: "Map of param name or 'Plugin::Param' to normalized 0.0..1.0 float." }
            },
            required: %w[preset_ref track_ref]
          }
        },
        {
          name: "scaffold_take_to_reaper",
          description: "Scaffold a Triptych::Take into REAPER: set BPM & time signature, stamp section markers, create role tracks, and place stems via InsertMediaOnTrack.",
          parameters: {
            type: "object",
            properties: {
              take_id: { type: "string", description: "Triptych::Take id (defaults to session's bound take if omitted)." }
            }
          }
        },
        {
          name: "midi_generate_section",
          description: "Generate section-aware MIDI (chord_progression, arpeggio, bassline, or euclidean_drums) onto a REAPER track using Take/Project tempo.",
          parameters: {
            type: "object",
            properties: {
              track_ref: { type: "string", description: "Target REAPER track name or index." },
              kind: { type: "string", enum: %w[chord_progression arpeggio bassline euclidean_drums] },
              section_name: { type: "string", description: "Optional Take section name (e.g. 'Chorus')." },
              start_bar: { type: "integer", description: "1-based start bar (default 1)." },
              bars: { type: "integer", description: "Length in bars (default 4)." },
              root: { type: "string", description: "Root note (e.g. 'C', 'F#', 'Bb')." },
              scale: { type: "string", description: "Scale quality (major, minor, dorian, mixolydian)." },
              hits: { type: "integer", description: "Euclidean hits (for euclidean_drums)." },
              steps: { type: "integer", description: "Euclidean steps (for euclidean_drums)." }
            },
            required: %w[track_ref kind]
          }
        },
        {
          name: "midi_capture_pattern",
          description: "Read MIDI notes back out of an existing REAPER MIDI item so the agent can inspect, transpose, or vary the user's hand-edited pattern.",
          parameters: {
            type: "object",
            properties: {
              track_ref: { type: "string", description: "Source REAPER track name or index." },
              item_index: { type: "integer", description: "0-based item index on track (default 0)." }
            },
            required: %w[track_ref]
          }
        }
      ].freeze

      module_function

      def openai_schemas
        DEFINITIONS.map do |d|
          {
            type: "function",
            function: {
              name: d[:name],
              description: d[:description],
              parameters: d[:parameters]
            }
          }
        end
      end

      def tool_names
        DEFINITIONS.map { |d| d[:name] }
      end

      def handles?(name)
        tool_names.include?(name.to_s)
      end

      def call(name, args = {}, bridge:, session: nil)
        a = stringify_keys(args || {})
        case name.to_s
        when "preset_capture_from_track"
          rec = StudioPreset.capture_from_track!(
            bridge,
            a["track_ref"],
            name: a["name"],
            kind: (a["kind"] || "fx_chain").to_sym,
            target_role: a["target_role"] || "general",
            source_work_id: session&.work_id,
            notes: a["notes"]
          )
          { ok: true, id: rec.id, slug: rec.slug, name: rec.name, plugins: rec.plugin_names, summary: rec.summary_line }
        when "preset_list"
          rel = StudioPreset.active.ordered
          presets = rel.to_a
          presets = presets.select { |p| p.target_role == a["role"].to_s } if a["role"].present?
          { ok: true, presets: presets.map { |p| { id: p.id, slug: p.slug, name: p.name, kind: p.kind.to_s, target_role: p.target_role, plugins: p.plugin_names } } }
        when "preset_inspect"
          rec = StudioPreset.find_by_slug_or_id(a["preset_ref"])
          return { ok: false, error: "Preset not found: #{a['preset_ref']}" } unless rec

          { ok: true, id: rec.id, slug: rec.slug, name: rec.name, kind: rec.kind.to_s, target_role: rec.target_role, fx_manifest: rec.payload["fx_manifest"] }
        when "preset_apply_to_track"
          rec = StudioPreset.find_by_slug_or_id(a["preset_ref"])
          return { ok: false, error: "Preset not found: #{a['preset_ref']}" } unless rec

          res = rec.apply_to_track!(
            bridge,
            a["track_ref"],
            mode: (a["mode"] || "replace").to_sym,
            param_overrides: a["param_overrides"] || {}
          )
          { ok: true }.merge(res)
        when "scaffold_take_to_reaper"
          tid = a["take_id"].presence || session&.take_id
          return { ok: false, error: "No take_id provided or bound to session" } unless tid

          take = Triptych::Take.find_by(id: tid)
          return { ok: false, error: "Take not found: #{tid}" } unless take

          ProjectScaffolder.new(bridge: bridge).scaffold_take!(take)
        when "midi_generate_section"
          MidiSectionWriter.new(bridge: bridge, take: session&.take).generate!(a)
        when "midi_capture_pattern"
          MidiSectionWriter.new(bridge: bridge, take: session&.take).capture_pattern(a["track_ref"], item_index: (a["item_index"] || 0).to_i)
        else
          { ok: false, error: "Unknown production tool: #{name}" }
        end
      rescue StandardError => e
        { ok: false, error: "#{e.class}: #{e.message}" }
      end

      def stringify_keys(obj)
        case obj
        when Hash then obj.each_with_object({}) { |(k, v), h| h[k.to_s] = stringify_keys(v) }
        when Array then obj.map { |v| stringify_keys(v) }
        else obj
        end
      end
    end
  end
end
